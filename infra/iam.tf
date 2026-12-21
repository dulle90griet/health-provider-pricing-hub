# IAM roles and policies for ECS

resource "aws_iam_role" "budibase_ecs_task" {
  name = "${var.PREFIX}${var.ENVIRONMENT}BudibaseTFRoleForECSTask"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      },
    ]
  })
}

resource "aws_iam_policy" "budibase_ecs_task_policy" {
  name = "${var.PREFIX}${var.ENVIRONMENT}BudibaseECSTaskPolicy"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ssmmessages:CreateDataChannel",
          "ssmmessages:OpenDataChannel",
          "ssmmessages:CreateControlChannel",
          "ssmmessages:OpenControlChannel"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "${data.aws_cloudwatch_log_group.budibase_ecs_task.arn}:*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "budibase_ecs_task_policy" {
  role       = aws_iam_role.budibase_ecs_task.name
  policy_arn = aws_iam_policy.budibase_ecs_task_policy.arn
}

# ECS task execution role

resource "aws_iam_role" "budibase_ecs_task_execution" {
  name = "${var.PREFIX}${var.ENVIRONMENT}BudibaseTFRoleForECSTaskExecution"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      },
    ]
  })
}

data "aws_iam_policy" "ecs_task_execution_role_policy" {
  arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_policy" "budibase_task_execution_kms_policy" {
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "kms:GenerateDataKeyWithoutPlaintext",
          "kms:Decrypt"
        ]
        Resource = [
          "${aws_kms_key.fargate_managed_storage.arn}",
          "${aws_kms_key.fargate_ephemeral_storage.arn}"
        ]
      }
    ]
  })
}

# Add these policies to the Task Execution Role

resource "aws_iam_role_policy_attachment" "budibase_task_execution_managed_policy" {
  role       = aws_iam_role.budibase_ecs_task_execution.name
  policy_arn = data.aws_iam_policy.ecs_task_execution_role_policy.arn
}

resource "aws_iam_role_policy_attachment" "budibase_task_execution_kms_policy" {
  role       = aws_iam_role.budibase_ecs_task_execution.name
  policy_arn = aws_iam_policy.budibase_task_execution_kms_policy.arn
}


# IAM roles and policies for Lambda execution

data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }

    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "create_instance_lambda_execution_role" {
  name               = "${var.PREFIX}${var.ENVIRONMENT}BudibaseRoleForCreateInstanceLambda"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

resource "aws_iam_role" "destroy_instance_lambda_execution_role" {
  name               = "${var.PREFIX}${var.ENVIRONMENT}BudibaseRoleForDestroyInstanceLambda"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

resource "aws_iam_role" "ci_checks_for_rds_lambda_execution_role" {
  name               = "${var.PREFIX}${var.ENVIRONMENT}ExecutionRoleForCIChecksForRDSLambda"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

resource "aws_iam_role" "seed_db_lambda_execution_role" {
  name               = "${var.PREFIX}${var.ENVIRONMENT}ExecutionRoleForSeedDBLambda"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

resource "aws_iam_role" "http_api_lambda_execution_role" {
  name               = "${var.PREFIX}${var.ENVIRONMENT}ExecutionRoleForHTTPAPILambda"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

resource "aws_iam_role" "db_operations_lambda_execution_role" {
  name               = "${var.PREFIX}${var.ENVIRONMENT}ExecutionRoleForDBOperationsLambda"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

data "aws_iam_policy_document" "generic_create_log_group_policy_doc" {
  statement {
    sid       = "GenericCreateLogGroup"
    effect    = "Allow"
    actions   = ["logs:CreateLogGroup"]
    resources = ["arn:aws:logs:${var.AWS_REGION}:${data.aws_caller_identity.current.account_id}:*"]
  }
}

data "aws_iam_policy_document" "generic_update_service_policy_doc" {
  statement {
    sid       = "GenericUpdateService"
    effect    = "Allow"
    actions   = ["ecs:UpdateService"]
    resources = ["arn:aws:ecs:${var.AWS_REGION}:${data.aws_caller_identity.current.account_id}:service/*"]
  }
}

data "aws_iam_policy_document" "create_instance_lambda_policy_doc" {
  source_policy_documents = [
    data.aws_iam_policy_document.generic_create_log_group_policy_doc.json,
    data.aws_iam_policy_document.generic_update_service_policy_doc.json
  ]

  statement {
    sid    = "CreateInstanceLambdaLogging"
    effect = "Allow"

    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]

    resources = ["arn:aws:logs:${var.AWS_REGION}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${var.PREFIX}-${var.ENVIRONMENT}-create-instance-lambda:*"]
  }
}

data "aws_iam_policy_document" "destroy_instance_lambda_policy_doc" {
  source_policy_documents = [
    data.aws_iam_policy_document.generic_create_log_group_policy_doc.json,
    data.aws_iam_policy_document.generic_update_service_policy_doc.json
  ]

  statement {
    sid    = "DestroyInstanceLambdaLogging"
    effect = "Allow"

    actions = [
      "logs:DestroyLogStream",
      "logs:PutLogEvents"
    ]

    resources = ["arn:aws:logs:${var.AWS_REGION}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${var.PREFIX}-${var.ENVIRONMENT}-destroy-instance-lambda:*"]
  }
}

data "aws_iam_policy_document" "ci_checks_for_rds_lambda_logging_policy_doc" {
  source_policy_documents = [
    data.aws_iam_policy_document.generic_create_log_group_policy_doc.json
  ]

  statement {
    sid    = "CIChecksForRDSLambdaLogging"
    effect = "Allow"

    actions = [
      "logs:DestroyLogStream",
      "logs:PutLogEvents",
    ]

    resources = ["arn:aws:logs:${var.AWS_REGION}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${var.PREFIX}-${var.ENVIRONMENT}-ci-checks-for-rds-lambda:*"]
  }
}

data "aws_iam_policy_document" "seed_db_lambda_logging_policy_doc" {
  source_policy_documents = [
    data.aws_iam_policy_document.generic_create_log_group_policy_doc.json
  ]

  statement {
    sid    = "SeedDBLambdaLogging"
    effect = "Allow"

    actions = [
      "logs:DestroyLogStream",
      "logs:PutLogEvents",
    ]

    resources = ["arn:aws:logs:${var.AWS_REGION}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${var.PREFIX}-${var.ENVIRONMENT}-seed-db-lambda:*"]
  }
}

data "aws_iam_policy_document" "http_api_lambda_logging_policy_doc" {
  source_policy_documents = [
    data.aws_iam_policy_document.generic_create_log_group_policy_doc.json
  ]

  statement {
    sid    = "SeedDBLambdaLogging"
    effect = "Allow"

    actions = [
      "logs:DestroyLogStream",
      "logs:PutLogEvents",
    ]

    resources = ["arn:aws:logs:${var.AWS_REGION}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${var.PREFIX}-${var.ENVIRONMENT}-http-api-lambda:*"]
  }
}

data "aws_iam_policy_document" "db_operations_lambda_logging_policy_doc" {
  source_policy_documents = [
    data.aws_iam_policy_document.generic_create_log_group_policy_doc.json
  ]

  statement {
    sid    = "SeedDBLambdaLogging"
    effect = "Allow"

    actions = [
      "logs:DestroyLogStream",
      "logs:PutLogEvents",
    ]

    resources = ["arn:aws:logs:${var.AWS_REGION}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${var.PREFIX}-${var.ENVIRONMENT}-db-operations-lambda:*"]
  }
}

data "aws_iam_policy_document" "db_operations_lambda_s3_access_policy_doc" {
  statement {
    sid    = "DBOperationsLambdaS3Access"
    effect = "Allow"

    actions = ["s3:GetObject"]

    resources = ["arn:aws:s3:::${var.PREFIX}-migration-data-${data.aws_caller_identity.current.account_id}-${var.AWS_REGION}-an/*"]
  }
}

data "aws_iam_policy_document" "lambdas_for_rds_secrets_access_policy_doc" {
  statement {
    sid    = "LambdasForRDSSecretsAccess"
    effect = "Allow"

    actions = [
      "secretsmanager:GetSecretValue",
    ]

    resources = [
      aws_db_instance.main.master_user_secret[0].secret_arn,
      aws_secretsmanager_secret.rds_connection_info.arn,
    ]
  }

  statement {
    sid    = "LambdasForRDSKMSAccess"
    effect = "Allow"

    actions = [
      "kms:Decrypt",
      # "kms:GenerateDataKey*",
    ]

    resources = [aws_kms_key.rds_master_user_secret.arn]
  }

  depends_on = [
    aws_db_instance.main,
    aws_secretsmanager_secret.rds_connection_info,
  ]
}

resource "aws_iam_policy" "create_instance_lambda_policy" {
  name        = "${var.PREFIX}${var.ENVIRONMENT}BudibasePolicyForCreateInstanceLambda"
  description = "Policy allowing the Budibase Create Instance Lambda to write logs and update the Budibase ECS service."
  policy      = data.aws_iam_policy_document.create_instance_lambda_policy_doc.json
}

resource "aws_iam_policy" "destroy_instance_lambda_policy" {
  name        = "${var.PREFIX}${var.ENVIRONMENT}BudibasePolicyForDestroyInstanceLambda"
  description = "Policy allowing the Budibase Destroy Instance Lambda to write logs and update the Budibase ECS service."
  policy      = data.aws_iam_policy_document.destroy_instance_lambda_policy_doc.json
}

resource "aws_iam_policy" "ci_checks_for_rds_lambda_logging_policy" {
  name        = "${var.PREFIX}${var.ENVIRONMENT}LoggingPolicyForCIChecksForRDSLambda"
  description = "Policy allowing the CI Checks for RDS Lambda to write logs"
  policy      = data.aws_iam_policy_document.ci_checks_for_rds_lambda_logging_policy_doc.json
}

resource "aws_iam_policy" "seed_db_lambda_logging_policy" {
  name        = "${var.PREFIX}${var.ENVIRONMENT}LoggingPolicyForSeedDBLambda"
  description = "Policy allowing the Seed DB Lambda to write logs"
  policy      = data.aws_iam_policy_document.seed_db_lambda_logging_policy_doc.json
}

resource "aws_iam_policy" "http_api_lambda_logging_policy" {
  name        = "${var.PREFIX}${var.ENVIRONMENT}LoggingPolicyForHTTPAPILambda"
  description = "Policy allowing the HTTP API Lambda to write logs"
  policy      = data.aws_iam_policy_document.http_api_lambda_logging_policy_doc.json
}

resource "aws_iam_policy" "db_operations_lambda_logging_policy" {
  name        = "${var.PREFIX}${var.ENVIRONMENT}LoggingPolicyForDBOperationsLambda"
  description = "Policy allowing the DB Operations Lambda to write logs"
  policy      = data.aws_iam_policy_document.db_operations_lambda_logging_policy_doc.json
}

resource "aws_iam_policy" "db_operations_lambda_s3_access_policy" {
  name        = "${var.PREFIX}${var.ENVIRONMENT}S3PolicyForDBOperationsLambda"
  description = "Policy allowing the DB Operations Lambda to access required S3 buckets and objects"
  policy      = data.aws_iam_policy_document.db_operations_lambda_s3_access_policy_doc.json
}

resource "aws_iam_policy" "lambdas_for_rds_secrets_access_policy" {
  name        = "${var.PREFIX}${var.ENVIRONMENT}SecretsPolicyForLambdasForRDS"
  description = "Policy allowing RDS-interfacing Lambdas to access required Secrets Manager secrets"
  policy      = data.aws_iam_policy_document.lambdas_for_rds_secrets_access_policy_doc.json

}

data "aws_iam_policy" "lambda_basic_execution_role_policy" {
  arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

data "aws_iam_policy" "lambda_eni_management_access_policy" {
  arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaENIManagementAccess"
}

resource "aws_iam_role_policy_attachment" "create_instance_lambda_policy_attachment" {
  role       = aws_iam_role.create_instance_lambda_execution_role.name
  policy_arn = aws_iam_policy.create_instance_lambda_policy.arn
}

resource "aws_iam_role_policy_attachment" "create_instance_lambda_basic_execution_attachment" {
  role       = aws_iam_role.create_instance_lambda_execution_role.name
  policy_arn = data.aws_iam_policy.lambda_basic_execution_role_policy.arn
}

resource "aws_iam_role_policy_attachment" "destroy_instance_lambda_policy_attachment" {
  role       = aws_iam_role.destroy_instance_lambda_execution_role.name
  policy_arn = aws_iam_policy.destroy_instance_lambda_policy.arn
}

resource "aws_iam_role_policy_attachment" "destroy_instance_lambda_basic_execution_attachment" {
  role       = aws_iam_role.destroy_instance_lambda_execution_role.name
  policy_arn = data.aws_iam_policy.lambda_basic_execution_role_policy.arn
}

resource "aws_iam_role_policy_attachment" "ci_checks_for_rds_lambda_logging_policy_attachment" {
  role       = aws_iam_role.ci_checks_for_rds_lambda_execution_role.name
  policy_arn = aws_iam_policy.ci_checks_for_rds_lambda_logging_policy.arn
}

resource "aws_iam_role_policy_attachment" "ci_checks_for_rds_secrets_access_policy_attachment" {
  role       = aws_iam_role.ci_checks_for_rds_lambda_execution_role.name
  policy_arn = aws_iam_policy.lambdas_for_rds_secrets_access_policy.arn
}

resource "aws_iam_role_policy_attachment" "ci_checks_for_rds_lambda_basic_execution_attachment" {
  role       = aws_iam_role.ci_checks_for_rds_lambda_execution_role.name
  policy_arn = data.aws_iam_policy.lambda_basic_execution_role_policy.arn
}

resource "aws_iam_role_policy_attachment" "ci_checks_for_rds_lambda_eni_managed_policy_attachment" {
  role       = aws_iam_role.ci_checks_for_rds_lambda_execution_role.name
  policy_arn = data.aws_iam_policy.lambda_eni_management_access_policy.arn
}

resource "aws_iam_role_policy_attachment" "seed_db_lambda_logging_policy_attachment" {
  role       = aws_iam_role.seed_db_lambda_execution_role.name
  policy_arn = aws_iam_policy.seed_db_lambda_logging_policy.arn
}

resource "aws_iam_role_policy_attachment" "seed_db_lambda_secrets_access_policy_attachment" {
  role       = aws_iam_role.seed_db_lambda_execution_role.name
  policy_arn = aws_iam_policy.lambdas_for_rds_secrets_access_policy.arn
}

resource "aws_iam_role_policy_attachment" "seed_db_lambda_basic_execution_attachment" {
  role       = aws_iam_role.seed_db_lambda_execution_role.name
  policy_arn = data.aws_iam_policy.lambda_basic_execution_role_policy.arn
}

resource "aws_iam_role_policy_attachment" "seed_db_lambda_eni_managed_policy_attachment" {
  role       = aws_iam_role.seed_db_lambda_execution_role.name
  policy_arn = data.aws_iam_policy.lambda_eni_management_access_policy.arn
}

resource "aws_iam_role_policy_attachment" "http_api_lambda_logging_policy_attachment" {
  role       = aws_iam_role.http_api_lambda_execution_role.name
  policy_arn = aws_iam_policy.http_api_lambda_logging_policy.arn
}

resource "aws_iam_role_policy_attachment" "http_api_secrets_access_policy_attachment" {
  role       = aws_iam_role.http_api_lambda_execution_role.name
  policy_arn = aws_iam_policy.lambdas_for_rds_secrets_access_policy.arn
}

resource "aws_iam_role_policy_attachment" "http_api_lambda_basic_execution_attachment" {
  role       = aws_iam_role.http_api_lambda_execution_role.name
  policy_arn = data.aws_iam_policy.lambda_basic_execution_role_policy.arn
}

resource "aws_iam_role_policy_attachment" "http_api_lambda_eni_managed_policy_attachment" {
  role       = aws_iam_role.http_api_lambda_execution_role.name
  policy_arn = data.aws_iam_policy.lambda_eni_management_access_policy.arn
}

resource "aws_iam_role_policy_attachment" "db_operations_lambda_logging_policy_attachment" {
  role       = aws_iam_role.db_operations_lambda_execution_role.name
  policy_arn = aws_iam_policy.db_operations_lambda_logging_policy.arn
}

resource "aws_iam_role_policy_attachment" "db_operations_lambda_secrets_access_policy_attachment" {
  role       = aws_iam_role.db_operations_lambda_execution_role.name
  policy_arn = aws_iam_policy.lambdas_for_rds_secrets_access_policy.arn
}

resource "aws_iam_role_policy_attachment" "db_operations_lambda_basic_execution_attachment" {
  role       = aws_iam_role.db_operations_lambda_execution_role.name
  policy_arn = data.aws_iam_policy.lambda_basic_execution_role_policy.arn
}

resource "aws_iam_role_policy_attachment" "db_operations_lambda_eni_managed_policy_attachment" {
  role       = aws_iam_role.db_operations_lambda_execution_role.name
  policy_arn = data.aws_iam_policy.lambda_eni_management_access_policy.arn
}

resource "aws_iam_role_policy_attachment" "db_operations_lambda_s3_access_policy_attachment" {
  role       = aws_iam_role.db_operations_lambda_execution_role.name
  policy_arn = aws_iam_policy.db_operations_lambda_s3_access_policy.arn
}

# IAM roles and policies for EventBridge Schedulers

resource "aws_iam_role" "budibase_spin_up_scheduler_role" {
  name = "${var.PREFIX}${var.ENVIRONMENT}SchedulerRoleForBudibaseSpinUp"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "scheduler.amazonaws.com"
        }
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]

  })
}

data "aws_iam_policy_document" "budibase_spin_up_scheduler_policy_doc" {
  statement {
    sid     = "BudibaseSpinUpScheduler"
    effect  = "Allow"
    actions = ["lambda:InvokeFunction"]
    resources = [
      aws_lambda_function.create_instance_lambda.arn,
      "${aws_lambda_function.create_instance_lambda.arn}:*"
    ]
  }
}

resource "aws_iam_policy" "budibase_spin_up_scheduler_policy" {
  name        = "${var.PREFIX}${var.ENVIRONMENT}SchedulerPolicyForCreateInstanceLambda"
  description = "Policy allowing the EventBridge Scheduler to invoke the Budibase Create Instance Lambda"
  policy      = data.aws_iam_policy_document.budibase_spin_up_scheduler_policy_doc.json
}

resource "aws_iam_role_policy_attachment" "create_instance_scheduler_policy_attachment" {
  role       = aws_iam_role.budibase_spin_up_scheduler_role.name
  policy_arn = aws_iam_policy.budibase_spin_up_scheduler_policy.arn
}

resource "aws_iam_role" "budibase_spin_down_scheduler_role" {
  name = "${var.PREFIX}${var.ENVIRONMENT}SchedulerRoleForBudibaseSpinDown"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "scheduler.amazonaws.com"
        }
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]

  })
}

data "aws_iam_policy_document" "budibase_spin_down_scheduler_policy_doc" {
  statement {
    sid     = "BudibaseSpinDownScheduler"
    effect  = "Allow"
    actions = ["lambda:InvokeFunction"]
    resources = [
      aws_lambda_function.destroy_instance_lambda.arn,
      "${aws_lambda_function.destroy_instance_lambda.arn}:*"
    ]
  }
}

resource "aws_iam_policy" "budibase_spin_down_scheduler_policy" {
  name        = "${var.PREFIX}${var.ENVIRONMENT}SchedulerPolicyForDestroyInstanceLambda"
  description = "Policy allowing the EventBridge Scheduler to invoke the Budibase Destroy Instance Lambda"
  policy      = data.aws_iam_policy_document.budibase_spin_down_scheduler_policy_doc.json
}

resource "aws_iam_role_policy_attachment" "destroy_instance_scheduler_policy_attachment" {
  role       = aws_iam_role.budibase_spin_down_scheduler_role.name
  policy_arn = aws_iam_policy.budibase_spin_down_scheduler_policy.arn
}

#######################################
## PDF GENERATION
#######################################
data "aws_iam_policy_document" "secure_bucket" {
  statement {
    sid     = "DenyInsecureTransport"
    effect  = "Deny"
    actions = ["s3:*"]
    resources = [
      aws_s3_bucket.pdf.arn,
      "${aws_s3_bucket.pdf.arn}/*",
    ]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "pdf" {
  bucket     = aws_s3_bucket.pdf.id
  policy     = data.aws_iam_policy_document.secure_bucket.json
  depends_on = [aws_s3_bucket_public_access_block.pdf]
}

resource "aws_iam_role" "pdf_renderer" {
  name               = "${var.PREFIX}-${var.ENVIRONMENT}-pdf-renderer"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

# CloudWatch Logs + ENI management for VPC-attached Lambdas
resource "aws_iam_role_policy_attachment" "pdf_renderer_vpc_logs" {
  role       = aws_iam_role.pdf_renderer.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

data "aws_iam_policy_document" "pdf_renderer" {
  statement {
    sid = "ReadWritePdfPrefix"
    actions = [
      "s3:PutObject",
      "s3:GetObject",
    ]
    resources = ["${aws_s3_bucket.pdf.arn}/${var.PDF_KEY_PREFIX}*"]
  }
  statement {
    sid = "UseKmsKey"
    actions = [
      "kms:GenerateDataKey",
      "kms:Decrypt",
    ]
    # resources = [local.pdf_kms_key_arn]
    resources = [aws_kms_key.pdf.arn]
  }
}

resource "aws_iam_role_policy" "pdf_renderer" {
  name   = "${var.PREFIX}-${var.ENVIRONMENT}-pdf-bucket-access"
  role   = aws_iam_role.pdf_renderer.id
  policy = data.aws_iam_policy_document.pdf_renderer.json
}

data "aws_iam_policy_document" "lambda_pdf_renderer_invocation_policy_doc" {
  statement {
    actions   = ["lambda:InvokeFunction"]
    resources = [aws_lambda_function.pdf_renderer_lambda.arn]
  }
}

resource "aws_iam_policy" "lambda_pdf_renderer_invocation_policy" {
  name   = "${var.PREFIX}-${var.ENVIRONMENT}-lambda-invoke-pdf-renderer"
  policy = data.aws_iam_policy_document.lambda_pdf_renderer_invocation_policy_doc.json
}

resource "aws_iam_role_policy_attachment" "http_api_lambda_pdf_renderer_invocation_policy_attachment" {
  role       = aws_iam_role.http_api_lambda_execution_role.name
  policy_arn = aws_iam_policy.lambda_pdf_renderer_invocation_policy.arn
}
