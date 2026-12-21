data "archive_file" "reqs_layer" {
  type        = "zip"
  source_dir  = "${path.module}/../build/reqs-layer"
  output_path = "${path.module}/../packages/layer/reqs_layer.zip"
}

resource "aws_s3_object" "reqs_layer" {
  bucket     = var.CODE_BUCKET
  key        = "layers/reqs-layer.zip"
  source     = data.archive_file.reqs_layer.output_path
  etag       = data.archive_file.reqs_layer.output_base64sha256
  depends_on = [data.archive_file.reqs_layer]
}

resource "aws_lambda_layer_version" "reqs_layer" {
  layer_name       = "${var.PREFIX}-${var.ENVIRONMENT}-reqs-layer"
  s3_bucket        = aws_s3_object.reqs_layer.bucket
  s3_key           = aws_s3_object.reqs_layer.key
  source_code_hash = data.archive_file.reqs_layer.output_base64sha256
}

data "archive_file" "psycopg_layer" {
  type        = "zip"
  source_dir  = "${path.module}/../build/psycopg-layer"
  output_path = "${path.module}/../packages/layer/psycopg_layer.zip"
}

resource "aws_s3_object" "psycopg_layer" {
  bucket     = var.CODE_BUCKET
  key        = "layers/psycopg-layer.zip"
  source     = data.archive_file.psycopg_layer.output_path
  etag       = data.archive_file.psycopg_layer.output_base64sha256
  depends_on = [data.archive_file.psycopg_layer]
}

resource "aws_lambda_layer_version" "psycopg_layer" {
  layer_name       = "${var.PREFIX}-${var.ENVIRONMENT}-psycopg-layer"
  s3_bucket        = aws_s3_object.psycopg_layer.bucket
  s3_key           = aws_s3_object.psycopg_layer.key
  source_code_hash = data.archive_file.psycopg_layer.output_base64sha256
}

data "archive_file" "calamine_layer" {
  type        = "zip"
  source_dir  = "${path.module}/../build/calamine-layer"
  output_path = "${path.module}/../packages/layer/calamine_layer.zip"
}

resource "aws_s3_object" "calamine_layer" {
  bucket     = var.CODE_BUCKET
  key        = "layers/calamine-layer.zip"
  source     = data.archive_file.calamine_layer.output_path
  etag       = data.archive_file.calamine_layer.output_base64sha256
  depends_on = [data.archive_file.calamine_layer]
}

resource "aws_lambda_layer_version" "calamine_layer" {
  layer_name       = "${var.PREFIX}-${var.ENVIRONMENT}-calamine-layer"
  s3_bucket        = aws_s3_object.calamine_layer.bucket
  s3_key           = aws_s3_object.calamine_layer.key
  source_code_hash = data.archive_file.calamine_layer.output_base64sha256
}

resource "aws_s3_object" "api_modules_layer" {
  bucket = var.CODE_BUCKET
  key    = "layers/api_modules_layer.zip"
  source = "${path.module}/../packages/layer/api_modules_layer.zip"
  etag   = filebase64sha256("${path.module}/../packages/layer/api_modules_layer.zip")
}

resource "aws_lambda_layer_version" "api_modules_layer" {
  layer_name       = "${var.PREFIX}-${var.ENVIRONMENT}-api-modules-layer"
  s3_bucket        = aws_s3_object.api_modules_layer.bucket
  s3_key           = aws_s3_object.api_modules_layer.key
  source_code_hash = filebase64sha256("${path.module}/../packages/layer/api_modules_layer.zip")
}

# data "archive_file" "create_instance_lambda_code" {
#   type        = "zip"
#   source_file = "${path.module}/../src/lambdas/create_budibase_instance.py"
#   output_path = "${path.module}/../packages/lambda-ecs/create_budibase_instance.zip"

# }

resource "aws_lambda_function" "create_instance_lambda" {
  # filename      = data.archive_file.create_instance_lambda_code.output_path
  function_name = "${var.PREFIX}-${var.ENVIRONMENT}-create-instance-lambda"
  s3_bucket     = var.CODE_BUCKET
  s3_key        = "create_budibase_instance/${var.LAMBDA_CREATE_SERVICE_VERSION}.zip"
  role          = aws_iam_role.create_instance_lambda_execution_role.arn
  handler       = "create_budibase_instance.lambda_handler"
  # code_sha256   = data.archive_file.create_instance_lambda_code.output_base64sha256

  source_code_hash = filebase64sha256("${path.module}/../src/lambdas/create_budibase_instance.py")

  runtime = "python3.12"
  publish = true

  environment {
    variables = {
      TARGET_CLUSTER_NAME = aws_ecs_cluster.budibase_cluster.name
      TARGET_SERVICE_NAME = aws_ecs_service.budibase_ecs_service.name
      ENVIRONMENT         = var.ENVIRONMENT
    }
  }
}

# data "archive_file" "destroy_instance_lambda_code" {
#   type        = "zip"
#   source_file = "${path.module}/../src/lambdas/destroy_budibase_instance.py"
#   output_path = "${path.module}/../packages/lambda-ecs/destroy_budibase_instance.zip"

# }

resource "aws_lambda_function" "destroy_instance_lambda" {
  # filename      = data.archive_file.destroy_instance_lambda_code.output_path
  function_name = "${var.PREFIX}-${var.ENVIRONMENT}-destroy-instance-lambda"
  s3_bucket     = var.CODE_BUCKET
  s3_key        = "destroy_budibase_instance/${var.LAMBDA_DESTROY_SERVICE_VERSION}.zip"
  role          = aws_iam_role.destroy_instance_lambda_execution_role.arn
  handler       = "destroy_budibase_instance.lambda_handler"
  # code_sha256   = data.archive_file.destroy_instance_lambda_code.output_base64sha256

  source_code_hash = filebase64sha256(("${path.module}/../src/lambdas/destroy_budibase_instance.py"))

  runtime = "python3.12"
  publish = true

  environment {
    variables = {
      TARGET_CLUSTER_NAME = aws_ecs_cluster.budibase_cluster.name
      TARGET_SERVICE_NAME = aws_ecs_service.budibase_ecs_service.name
      ENVIRONMENT         = var.ENVIRONMENT
    }
  }
}

resource "aws_lambda_function" "ci_checks_for_rds_lambda" {
  function_name = "${var.PREFIX}-${var.ENVIRONMENT}-ci-checks-for-rds-lambda"
  s3_bucket     = var.CODE_BUCKET
  s3_key        = "ci_checks_for_rds/${var.LAMBDA_CI_CHECKS_FOR_RDS_VERSION}.zip"
  role          = aws_iam_role.ci_checks_for_rds_lambda_execution_role.arn
  handler       = "ci_checks_for_rds.lambda_handler"

  source_code_hash = filebase64sha256(("${path.module}/../src/lambdas/ci_checks_for_rds.py"))

  runtime = "python3.12"
  publish = true
  layers  = [aws_lambda_layer_version.psycopg_layer.arn]
  timeout = 30

  vpc_config {
    subnet_ids = tolist([
      for key in var.SUBNETS_BY_ENV[var.ENVIRONMENT] :
      aws_subnet.private[key].id
    ])
    security_group_ids = [aws_security_group.lambdas_for_rds.id]
  }

  # depends_on = [
  #   aws_iam_role_policy_attachment.ci_checks_for_rds_lambda_policy_attachment,
  #   aws_iam_role_policy_attachment.ci_checks_for_rds_lambda_secrets_access_policy_attachment,
  #   aws_iam_role_policy_attachment.ci_checks_for_rds_lambda_basic_execution_attachment,
  #   aws_iam_role_policy_attachment.ci_checks_for_rds_lambda_eni_managed_policy_attachment,
  #   aws_vpc_security_group_egress_rule.allow_lambda_egress_to_rds,
  #   aws_vpc_security_group_egress_rule.allow_lambda_https_egress_to_internet,
  #   aws_vpc_security_group_egress_rule.allow_psql_egress_from_rds,
  #   aws_vpc_security_group_ingress_rule.allow_lambda_ingress_to_rds,
  #   aws_route_table_private["0"],   # - and associations?
  #   aws_nat_gateway.ngw["0"],
  # ]
}

resource "aws_lambda_function" "seed_db_lambda" {
  function_name = "${var.PREFIX}-${var.ENVIRONMENT}-seed-db-lambda"
  s3_bucket     = var.CODE_BUCKET
  s3_key        = "seed_db/${var.LAMBDA_SEED_DB_VERSION}.zip"
  role          = aws_iam_role.seed_db_lambda_execution_role.arn
  handler       = "seed_db.lambda_handler"

  source_code_hash = filebase64sha256("${path.module}/../src/lambdas/seed_db.py")

  runtime = "python3.12"
  publish = true
  layers  = [aws_lambda_layer_version.psycopg_layer.arn]
  timeout = 30

  vpc_config {
    subnet_ids = tolist([
      for key in var.SUBNETS_BY_ENV[var.ENVIRONMENT] :
      aws_subnet.private[key].id
    ])
    security_group_ids = [aws_security_group.lambdas_for_rds.id]
  }
}

resource "aws_lambda_function" "http_api_lambda" {
  function_name = "${var.PREFIX}-${var.ENVIRONMENT}-http-api-lambda"
  s3_bucket     = var.CODE_BUCKET
  s3_key        = "http_api/${var.LAMBDA_HTTP_API_VERSION}.zip"
  role          = aws_iam_role.http_api_lambda_execution_role.arn
  handler       = "http_api.lambda_handler"

  source_code_hash = filebase64sha256("${path.module}/../src/lambdas/http_api.py")

  runtime = "python3.12"
  publish = true
  timeout = 30
  layers = [
    aws_lambda_layer_version.reqs_layer.arn,
    aws_lambda_layer_version.psycopg_layer.arn,
    aws_lambda_layer_version.api_modules_layer.arn,
    var.LAMBDA_POWERTOOLS_LAYER_ARN,
  ]

  vpc_config {
    subnet_ids = tolist([
      for key in var.SUBNETS_BY_ENV[var.ENVIRONMENT] :
      aws_subnet.private[key].id
    ])
    security_group_ids = [aws_security_group.lambdas_for_rds.id]
  }

  environment {
    variables = {
      "RDS_LOGIN_SECRET"      = aws_secretsmanager_secret.rds_connection_info.name,
      "PDF_RENDERER_FUNCTION" = aws_lambda_function.pdf_renderer_lambda.arn,
    }
  }
}

# Create an empty Lambda function with permissions necessary to run DB queries
# FOR USE BY ENGINEERS ONLY
data "archive_file" "dummy_code" {
  type        = "zip"
  output_path = "${path.module}/../packages/temp/dummy_code.zip"

  source {
    content  = "def lambda_handler(event, context):\n    return None"
    filename = "dummy_code.py"
  }
}

resource "aws_lambda_function" "db_operations_lambda" {
  function_name = "${var.PREFIX}-${var.ENVIRONMENT}-db-operations-lambda"
  role          = aws_iam_role.db_operations_lambda_execution_role.arn
  handler       = "dummy_code.lambda_handler"

  filename         = data.archive_file.dummy_code.output_path
  source_code_hash = data.archive_file.dummy_code.output_base64sha256

  runtime = "python3.12"
  publish = true
  layers = [
    aws_lambda_layer_version.psycopg_layer.arn,
    aws_lambda_layer_version.calamine_layer.arn,
    "arn:aws:lambda:eu-west-2:336392948345:layer:AWSSDKPandas-Python312:32",
  ]
  timeout = 30

  vpc_config {
    subnet_ids = tolist([
      for key in var.SUBNETS_BY_ENV[var.ENVIRONMENT] :
      aws_subnet.private[key].id
    ])
    security_group_ids = [aws_security_group.lambdas_for_rds.id]
  }

  environment {
    variables = {
      "RDS_LOGIN_SECRET" = aws_secretsmanager_secret.rds_connection_info.name
    }
  }

  lifecycle {
    ignore_changes = [filename, source_code_hash]
  }
}


#######################################
## PDF GENERATION
#######################################

# NOTE: the image tag must already exist in ECR when this is created.
# First run:  terraform apply -target=aws_ecr_repository.pdf_renderer
# then build and push the image, then run a full `terraform apply`.
resource "aws_lambda_function" "pdf_renderer_lambda" {
  function_name = "${var.PREFIX}-${var.ENVIRONMENT}-render-pdf-lambda"
  role          = aws_iam_role.pdf_renderer.arn
  package_type  = "Image"
  image_uri     = "${local.pdf_ecr_repository_url}:${var.PDF_RENDERER_IMAGE_VERSION}"
  architectures = ["arm64"]
  memory_size   = 2048
  timeout       = 25 # keep under the API Gateway HTTP API 30s limit

  vpc_config {
    subnet_ids         = values(aws_subnet.private)[*].id
    security_group_ids = [aws_security_group.pdf_renderer.id]
  }

  environment {
    variables = {
      BUCKET_NAME = aws_s3_bucket.pdf.id
      KEY_PREFIX  = var.PDF_KEY_PREFIX
      # KMS_KEY_ID              = local.pdf_kms_key_arn
      KMS_KEY_ID              = aws_kms_key.pdf.arn
      URL_TTL_SECONDS         = "300"
      POWERTOOLS_SERVICE_NAME = "pdf-renderer"
      POWERTOOLS_LOG_LEVEL    = "INFO"
    }
  }

  depends_on = [
    # data.aws_cloudwatch_log_group.pdf_renderer,
    aws_iam_role_policy_attachment.pdf_renderer_vpc_logs,
    aws_iam_role_policy.pdf_renderer,
  ]
}
