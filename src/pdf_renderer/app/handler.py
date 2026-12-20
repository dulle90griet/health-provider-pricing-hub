"""PDF renderer Lambda.

Input event (sent by the API Lambda, synchronous invoke):
    {
      "tender_id": "T-2026-0142",      # used for the S3 key and filename (sanitised)
      "data": { ... }                  # context passed to the Jinja2 template
    }

Output:
    {"url": "<presigned GET url>", "key": "...", "expires_in": 300, "bytes": 12345}

This function has no database access and no internet access. The API Lambda
fetches the data; this function only renders and stores.
"""

import os
import re
import uuid
from datetime import datetime, timezone
from decimal import Decimal, InvalidOperation
from pathlib import Path
from urllib.parse import urlparse
from urllib.request import url2pathname

import boto3
from aws_lambda_powertools import Logger
from botocore.config import Config
from jinja2 import Environment, FileSystemLoader, StrictUndefined
from weasyprint import HTML

# Imported at module level so WeasyPrint's native libraries load during the
# init phase, not on the first request.
try:
    from weasyprint import default_url_fetcher
except ImportError:  # the fetcher API was reworked in 68.0; see note in README/notes
    default_url_fetcher = None

logger = Logger(service="pdf-renderer")

BUCKET_NAME = os.environ["BUCKET_NAME"]
KEY_PREFIX = os.environ.get("KEY_PREFIX", "tenders/")
KMS_KEY_ID = os.environ["KMS_KEY_ID"]
URL_TTL_SECONDS = int(os.environ.get("URL_TTL_SECONDS", "300"))
ALLOWED_TEMPLATES = {"tender"}

APP_DIR = Path(__file__).parent
TEMPLATE_DIR = APP_DIR / "templates"
ASSET_DIR = APP_DIR / "assets"  # optional: logo.png etc. bundled in the image

# SigV4 + regional virtual-hosted endpoint so presigned URLs work with SSE-KMS buckets.
s3 = boto3.client(
    "s3",
    config=Config(signature_version="s3v4", s3={"addressing_style": "virtual"}),
)


def _money(value, currency: str = "") -> str:
    try:
        number = Decimal(str(value))
    except (InvalidOperation, ValueError):
        return str(value)
    return f"{currency}{number:,.2f}"


# autoescape=True: tender/supplier names are untrusted. StrictUndefined: fail loudly
# on a missing field rather than silently printing a blank in a commercial document.
jinja = Environment(
    loader=FileSystemLoader(TEMPLATE_DIR),
    autoescape=True,
    undefined=StrictUndefined,
)
jinja.filters["money"] = _money


def locked_down_fetcher(url, *args, **kwargs):
    """Allow only data: URIs and files under ASSET_DIR. Everything else is refused.

    The VPC has no route to the internet either, so this is defence in depth.
    """
    if url.startswith("data:"):
        return default_url_fetcher(url, *args, **kwargs)

    parsed = urlparse(url)
    if parsed.scheme == "file":
        path = Path(url2pathname(parsed.path)).resolve()
        if ASSET_DIR.resolve() in path.parents:
            return default_url_fetcher(url, *args, **kwargs)

    raise ValueError(f"Blocked resource fetch: {parsed.scheme or 'unknown'} URL")


_SAFE = re.compile(r"[^A-Za-z0-9._-]")


def _safe(value: str) -> str:
    return _SAFE.sub("-", str(value))[:80]


@logger.inject_lambda_context
def handler(event, context):
    template_name = "tender"
    # template_name = event.get("template", "tender")
    # if template_name not in ALLOWED_TEMPLATES:
    #     raise ValueError(f"Unknown template: {template_name!r}")
    if "tender_id" not in event or "data" not in event:
        raise ValueError("Event must contain 'tender_id' and 'data'")

    tender_id = _safe(event["tender_id"])

    html = jinja.get_template(f"{template_name}.html.j2").render(
        **event["data"],
        generated_at=datetime.now(timezone.utc),
    )

    pdf_bytes = HTML(
        string=html,
        base_url=ASSET_DIR.as_uri() + "/",
        url_fetcher=locked_down_fetcher,
    ).write_pdf()

    key = f"{KEY_PREFIX}{tender_id}/{uuid.uuid4().hex}.pdf"
    filename = f"tender-{tender_id}.pdf"

    s3.put_object(
        Bucket=BUCKET_NAME,
        Key=key,
        Body=pdf_bytes,
        ContentType="application/pdf",
        ServerSideEncryption="aws:kms",
        SSEKMSKeyId=KMS_KEY_ID,
    )

    url = s3.generate_presigned_url(
        "get_object",
        Params={
            "Bucket": BUCKET_NAME,
            "Key": key,
            "ResponseContentType": "application/pdf",
            "ResponseContentDisposition": f'inline; filename="{filename}"',
        },
        ExpiresIn=URL_TTL_SECONDS,
    )

    logger.info("PDF rendered", extra={"key": key, "bytes": len(pdf_bytes)})
    return {
        "url": url,
        "key": key,
        "expires_in": URL_TTL_SECONDS,
        "bytes": len(pdf_bytes),
    }
