"""Provides route method for /pdf/tender API route."""

import json
import os

import boto3
from psycopg.sql import SQL
from aws_lambda_powertools.event_handler.exceptions import InternalServerError
from hub_api.logger import logger
from hub_api.db import DatabaseCursor
from hub_api.resolver.serializer import CustomJSONEncoder
from hub_api.models.params import SortClauses
from hub_api.routes import get_tender_single


# @app.get("/pdf/tender/<tender_id>")
def get_tender_pdf(
    tender_id: int,
) -> dict:
    """GET method triggers generation of tender PDF and returns URL."""

    lambda_client = boto3.client("lambda")
    RENDERER = os.environ.get("PDF_RENDERER_FUNCTION", None)

    details = get_tender_single(tender_id)[0]

    # HACKY FOR NOW: MANUAL UNPAGINATED RICH TENDER LINE ITEMS

    OVERHEAD_RECOVERY_ON_LABOUR_COST_GBP = """
        base.labour_cost_gbp * base.overhead_recovery_on_labour_percentage / 100
    """
    FULLY_ABSORBED_COST_GBP = f"""
        base.labour_cost_gbp + ({OVERHEAD_RECOVERY_ON_LABOUR_COST_GBP}) + base.direct_cost_gbp
    """
    PROFIT_MARGIN_GBP = f"""
        ({FULLY_ABSORBED_COST_GBP})
        / (1 - (base.required_profit_margin_percentage / 100))
        * (base.required_profit_margin_percentage / 100)
    """
    RECOMMENDED_UNIT_PRICE_GBP = f"""
        ({FULLY_ABSORBED_COST_GBP}) + ({PROFIT_MARGIN_GBP})
    """
    UNIT_PRICE_TO_USE = """
        COALESCE(base.unit_price_override_gbp, base.our_current_unit_price_gbp)
    """
    ANNUAL_SALES_GBP = f"({UNIT_PRICE_TO_USE}) * base.total_number_pa"
    ANNUAL_LABOUR_GBP = "base.labour_cost_gbp * base.total_number_pa"
    ANNUAL_DIRECT_GBP = "base.direct_cost_gbp * base.total_number_pa"
    ANNUAL_OVERHEAD_GBP = (
        f"({OVERHEAD_RECOVERY_ON_LABOUR_COST_GBP}) * base.total_number_pa"
    )
    ANNUAL_TOTAL_GBP = f"""
        ({ANNUAL_LABOUR_GBP}) + ({ANNUAL_DIRECT_GBP}) + ({ANNUAL_OVERHEAD_GBP})
    """
    ANNUAL_PROFIT_GBP = f"({ANNUAL_SALES_GBP}) - ({ANNUAL_TOTAL_GBP})"

    BASE_CTE_SQL = """
        WITH
            tender_line_items_filtered AS (
                SELECT *
                FROM tenders_services
                WHERE tender_id = {tender_id}
            )
            ,labour_costs_summed AS (
                SELECT
                    lc.service_id
                    ,SUM(jt.hourly_rate_gbp * lc.required_time_mins / 60)
                        AS total_cost_gbp
                FROM labour_cost lc
                LEFT OUTER JOIN job_title jt
                    ON lc.title_engaged_id = jt.id
                WHERE lc.service_id
                    IN (SELECT service_id FROM tender_line_items_filtered)
                GROUP BY service_id
            )
            ,direct_costs_summed AS (
                SELECT
                    dc.service_id
                    ,SUM(dc.quantity * c.default_unit_cost_gbp) AS total_cost_gbp
                FROM direct_cost dc
                LEFT OUTER JOIN consumable c
                    ON dc.consumable_id = c.id
                WHERE service_id
                    IN (SELECT service_id FROM tender_line_items_filtered)
                GROUP BY service_id
            )
            ,base AS (
                SELECT
                    ft.tender_id
                    ,t.tender_title
                    ,s.category AS service_category
                    ,ft.service_id
                    ,s.service_name AS service
                    ,ft.total_number_pa
                    ,COALESCE(lc.total_cost_gbp, 0) AS labour_cost_gbp
                    ,200 AS overhead_recovery_on_labour_percentage
                    ,COALESCE(dc.total_cost_gbp, 0) AS direct_cost_gbp
                    ,s.required_profit_margin_percentage
                    ,s.our_current_unit_price_gbp
                    ,ft.unit_price_override_gbp
                FROM tender_line_items_filtered ft
                LEFT OUTER JOIN tender t
                    ON ft.tender_id = t.id
                LEFT OUTER JOIN service s
                    ON ft.service_id = s.id
                LEFT OUTER JOIN labour_costs_summed lc
                    ON ft.service_id = lc.service_id
                LEFT OUTER JOIN direct_costs_summed dc
                    ON ft.service_id = dc.service_id
            )
    """

    sort_clause_sql = SortClauses("base.service_category", "base.service").to_sql()

    get_rich_line_items_sql = SQL(f"""
        {BASE_CTE_SQL}
        SELECT
            base.tender_id
            ,base.tender_title
            ,base.service_category
            ,base.service_id
            ,base.service
            ,base.total_number_pa
            ,ROUND(base.labour_cost_gbp, 4) AS unit_labour_cost_gbp
            ,base.overhead_recovery_on_labour_percentage
            ,ROUND({OVERHEAD_RECOVERY_ON_LABOUR_COST_GBP}, 4)
                AS overhead_recovery_on_labour_cost_gbp
            ,ROUND(base.direct_cost_gbp, 4) AS unit_direct_cost_gbp
            ,ROUND({FULLY_ABSORBED_COST_GBP}, 4) AS fully_absorbed_cost_gbp
            ,base.required_profit_margin_percentage
            ,ROUND({PROFIT_MARGIN_GBP}, 4) AS profit_margin_gbp
            ,ROUND({RECOMMENDED_UNIT_PRICE_GBP}, 4) AS recommended_unit_price_gbp
            ,base.our_current_unit_price_gbp
            ,base.unit_price_override_gbp
            ,ROUND({ANNUAL_SALES_GBP}, 4) AS annual_sales_gbp
            ,ROUND({ANNUAL_LABOUR_GBP}, 4) AS annual_labour_gbp
            ,ROUND({ANNUAL_DIRECT_GBP}, 4) as annual_direct_gbp
            ,ROUND({ANNUAL_OVERHEAD_GBP}, 4) as annual_overhead_gbp
            ,ROUND({ANNUAL_TOTAL_GBP}, 4) AS annual_total_gbp
            ,ROUND({ANNUAL_PROFIT_GBP}, 4) AS annual_profit_gbp
        FROM base
        {{sort_clause}}
    """).format(
        tender_id=tender_id,
        sort_clause=sort_clause_sql,
    )

    with DatabaseCursor() as cursor:
        cursor.execute(get_rich_line_items_sql)
        results = cursor.fetchall()
    items = []
    for result in results:
        recommended_total = (
            result["total_number_pa"] * result["recommended_unit_price_gbp"]
        )
        proposed_unit = (
            result["unit_price_override_gbp"] or result["our_current_unit_price_gbp"]
        )
        proposed_total = result["total_number_pa"] * proposed_unit

        items.append(
            {
                "category": result["service_category"],
                "service": result["service"],
                "total_number_pa": result["total_number_pa"],
                "recommended_unit_price": result["recommended_unit_price_gbp"],
                "recommended_total": recommended_total,
                "proposed_unit_price": proposed_unit,
                "proposed_total": proposed_total,
            }
        )

    totals = {
        "recommended_grand_total": sum(x["recommended_total"] for x in items),
        "proposed_grand_total": sum(x["proposed_total"] for x in items),
    }

    data = {
        "details": details,
        "items": items,
        "totals": totals,
    }

    logger.info("data: %s", data)

    response = lambda_client.invoke(
        FunctionName=RENDERER,
        InvocationType="RequestResponse",
        Payload=json.dumps(
            {
                "tender_id": tender_id,
                "data": data,
            },
            cls=CustomJSONEncoder,
        ),
    )
    result = json.loads(response["Payload"].read())

    if response.get("FunctionError"):
        logger.error("PDF renderer failed", extra={"render_error": result})
        raise InternalServerError("PDF generation failed")

    return {"url": result["url"], "expires_in": result["expires_in"]}
