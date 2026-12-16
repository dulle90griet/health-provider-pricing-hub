import os
import logging
import json
import boto3
import psycopg


logger = logging.getLogger("logger")
logger.setLevel(logging.INFO)


def initialize_database(psql_conn):
    with psql_conn.cursor() as cur:
        initialize_database_sql = """
            -- Dependent tables
            DROP TABLE IF EXISTS "tenders_services";
            DROP TABLE IF EXISTS "tender";
            DROP TABLE IF EXISTS "direct_cost";
            DROP TABLE IF EXISTS "labour_cost";
            DROP TABLE IF EXISTS "job_title";

            -- Independent tables
            DROP TABLE IF EXISTS "client";
            DROP TABLE IF EXISTS "overhead_cost";
            DROP TABLE IF EXISTS "service";
            DROP TABLE IF EXISTS "consumable";
            DROP TABLE IF EXISTS "department";

            CREATE TABLE "department" (
                "id" SERIAL PRIMARY KEY NOT NULL
                ,"name" varchar(50) NOT NULL
            );

            CREATE TABLE "job_title" (
                "id" SERIAL PRIMARY KEY NOT NULL
                ,"department_id" int NOT NULL
                ,"title" varchar(50) NOT NULL
                ,"default_ft_weekly_hours" decimal(3,1) NOT NULL
                ,"default_lunch_break_mins" int NOT NULL
                ,"hourly_rate_gbp" decimal(9,4) NOT NULL
                ,"default_annual_holiday_days" decimal(3,1)
                ,"default_annual_training_days" decimal(3,1)
                ,"default_annual_sick_days" decimal(3,1)
            );

            CREATE TABLE "consumable" (
                "id" SERIAL PRIMARY KEY NOT NULL
                ,"consumable_name" varchar(100) NOT NULL
                ,"default_unit_cost_gbp" decimal(8,4)
            );

            CREATE TABLE "service" (
                "id" SERIAL PRIMARY KEY NOT NULL
                ,"pillar" varchar(50) NOT NULL
                ,"category" varchar(50) NOT NULL
                ,"service_name" varchar(75) NOT NULL
                ,"xero_code" int NOT NULL
                ,"overhead_recovery_on_labour_percentage" int NOT NULL
                ,"required_profit_margin_percentage" decimal(5,2) NOT NULL
                ,"acceptable_market_price_gbp" decimal(10,4)
                ,"our_current_unit_price_gbp" decimal(10,4) NOT NULL
                ,"new_unit_price_gbp" decimal(10,4)
                ,"new_day_rate_gbp" decimal(11,4)
                ,"comments" varchar(100)
            );

            CREATE TABLE "overhead_cost" (
                "id" SERIAL PRIMARY KEY NOT NULL
                ,"cost_type" varchar(30) NOT NULL
                ,"cost_description" varchar(30) NOT NULL
                ,"budgeted_spend_gbp" int NOT NULL
            );

            CREATE TABLE "labour_cost" (
                "service_id" int NOT NULL
                ,"title_engaged_id" int NOT NULL
                ,"required_time_mins" int NOT NULL
                ,PRIMARY KEY ("service_id", "title_engaged_id")
            );

            CREATE TABLE "direct_cost" (
                "service_id" int NOT NULL
                ,"consumable_id" int NOT NULL
                ,"quantity" int NOT NULL
                -- ,"cost_gbp" decimal(7,4) NOT NULL
                ,PRIMARY KEY ("service_id", "consumable_id")
            );

            CREATE TABLE "client" (
                "id" SERIAL PRIMARY KEY NOT NULL
                ,"client_name" varchar(50) NOT NULL
            );

            CREATE TABLE "tender" (
                "id" SERIAL PRIMARY KEY NOT NULL
                ,"tender_title" varchar(50) NOT NULL
                ,"client_id" int NOT NULL
                ,"projected_sales_value_gbp" int NOT NULL
                ,"date_created" timestamp NOT NULL
            );

            CREATE TABLE "tenders_services" (
                "tender_id" int NOT NULL
                ,"service_id" int NOT NULL
                ,"total_number_pa" int NOT NULL
                ,"unit_price_override_gbp" decimal(10,4)
                ,PRIMARY KEY ("tender_id", "service_id")
            );

            ALTER TABLE "job_title" ADD FOREIGN KEY ("department_id") REFERENCES "department" ("id");
            ALTER TABLE "job_title" ADD CONSTRAINT uq_job_title_title UNIQUE ("title");

            ALTER TABLE "consumable" ADD CONSTRAINT uq_consumable_consumable_name UNIQUE ("consumable_name");

            ALTER TABLE "service" ADD CONSTRAINT uq_service_category_service_name UNIQUE("category", "service_name");

            ALTER TABLE "overhead_cost" ADD CONSTRAINT uq_overhead_cost_cost_description UNIQUE ("cost_description");

            ALTER TABLE "labour_cost" ADD FOREIGN KEY ("service_id") REFERENCES "service" ("id");
            ALTER TABLE "labour_cost" ADD FOREIGN KEY ("title_engaged_id") REFERENCES "job_title" ("id");

            ALTER TABLE "direct_cost" ADD FOREIGN KEY ("service_id") REFERENCES "service" ("id");
            ALTER TABLE "direct_cost" ADD FOREIGN KEY ("consumable_id") REFERENCES "consumable" ("id");

            ALTER TABLE "tender" ADD FOREIGN KEY ("client_id") REFERENCES "client" ("id");
            ALTER TABLE "tender" ADD CONSTRAINT uq_tender_client_id_tender_title UNIQUE ("client_id", "tender_title");

            ALTER TABLE "tenders_services" ADD FOREIGN KEY ("tender_id") REFERENCES "tender" ("id");
            ALTER TABLE "tenders_services" ADD FOREIGN KEY ("service_id") REFERENCES "service" ("id");
        """
        cur.execute(initialize_database_sql)

        list_tables_sql = """
            SELECT * FROM pg_catalog.pg_tables
                WHERE schemaname = 'public';
        """
        cur.execute(list_tables_sql)
        res = cur.fetchall()
        logger.info("%s tables in database sent to output file", len(res))
        return res


def lambda_handler(event, context):
    # Logic to fetch RDS connection details using SSM Secret
    # TO BE MODULARIZED
    secrets_manager = boto3.client("secretsmanager")
    logger.info("Fetching RDS login secret")
    rds_secret = secrets_manager.get_secret_value(
        SecretId=os.environ["RDS_LOGIN_SECRET"]
    )
    rds_secret_json = json.loads(rds_secret["SecretString"])
    logger.info("Fetching RDS master user secret")
    rds_user_secret = secrets_manager.get_secret_value(
        SecretId=rds_secret_json["user_secret"]
    )
    rds_user_secret_json = json.loads(rds_user_secret["SecretString"])

    config = {
        "host": rds_secret_json["host"],
        "port": rds_secret_json["port"],
        "dbname": rds_secret_json["dbname"],
        "user": rds_user_secret_json["username"],
        "password": rds_user_secret_json["password"],
    }

    results = {}

    conn_info = " ".join(f"{key}={value}" for key, value in config.items())
    with psycopg.connect(conn_info) as conn:
        logger.info("(Re-)initializing database")
        results["tables_in_db"] = initialize_database(conn)

    return {"statusCode": 200, "body": json.dumps(results, default=str)}
