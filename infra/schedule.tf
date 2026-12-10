resource "aws_scheduler_schedule" "budibase_spin_up" {
  name  = "${var.PREFIX}-${var.ENVIRONMENT}-fargate-spin-up"
  state = "ENABLED"

  schedule_expression          = "cron(45 8 ? * MON-FRI *)"
  schedule_expression_timezone = "Europe/London"

  target {
    arn      = aws_lambda_function.create_instance_lambda.arn
    role_arn = aws_iam_role.budibase_spin_up_scheduler_role.arn


    retry_policy {
      maximum_event_age_in_seconds = 32400 # 9 hours
      maximum_retry_attempts       = 185   # max
    }
  }

  flexible_time_window {
    mode                      = "FLEXIBLE"
    maximum_window_in_minutes = 5
  }
}

resource "aws_scheduler_schedule" "budibase_spin_down" {
  name  = "${var.PREFIX}-${var.ENVIRONMENT}-fargate-spin-down"
  state = "ENABLED"

  schedule_expression          = "cron(15 18 ? * MON-FRI *)"
  schedule_expression_timezone = "Europe/London"

  target {
    arn      = aws_lambda_function.destroy_instance_lambda.arn
    role_arn = aws_iam_role.budibase_spin_down_scheduler_role.arn


    retry_policy {
      maximum_event_age_in_seconds = 50400 # 14 hours
      maximum_retry_attempts       = 185   # max
    }
  }

  flexible_time_window {
    mode                      = "FLEXIBLE"
    maximum_window_in_minutes = 15
  }
}