# Build (match the architecture you set in Terraform, arm64 is cheaper on Lambda):
#   docker buildx build --platform linux/arm64 --provenance=false -t pdf-renderer:local .
#
# Lambda needs a single-platform image manifest, hence --provenance=false.

ARG PYTHON_VERSION=3.13
FROM public.ecr.aws/lambda/python:${PYTHON_VERSION}

# Native libraries WeasyPrint loads at runtime. Pango pulls in HarfBuzz,
# FreeType and fontconfig as dependencies.
RUN dnf install -y pango fontconfig \
    && dnf clean all \
    && rm -rf /var/cache/dnf


# Fonts intended for use by the Lambda image must be placed as .ttf/.otf files
# in the pdf_renderer/fonts folder. Lambda images ship by default with no fonts.ss.
COPY fonts/ /usr/share/fonts/app/
# Build the fontconfig cache at image-build time so cold starts don't pay for it
# (the Lambda filesystem is read-only apart from /tmp).
RUN fc-cache -f

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt --target "${LAMBDA_TASK_ROOT}"

COPY app/ ${LAMBDA_TASK_ROOT}/app/
COPY templates/ ${LAMBDA_TASK_ROOT}/app/templates/

# Anything that wants to write a cache must write to /tmp.
ENV XDG_CACHE_HOME=/tmp/.cache \
    PYTHONDONTWRITEBYTECODE=1

CMD ["app.handler.handler"]
