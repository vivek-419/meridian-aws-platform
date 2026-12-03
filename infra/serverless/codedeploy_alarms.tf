# ---------------------------------------------------------------------------
# CodeDeploy for Lambda Canary (10% for 5 minutes) + Auto-Rollback
# ---------------------------------------------------------------------------
data "aws_iam_policy_document" "codedeploy_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["codedeploy.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "codedeploy_lambda" {
  count              = var.enable_codedeploy ? 1 : 0
  name               = "meridian-codedeploy-lambda"
  assume_role_policy = data.aws_iam_policy_document.codedeploy_assume.json
}

resource "aws_iam_role_policy_attachment" "codedeploy_lambda" {
  count      = var.enable_codedeploy ? 1 : 0
  role       = aws_iam_role.codedeploy_lambda[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSCodeDeployRoleForLambda"
}

resource "aws_codedeploy_app" "orders_lambda" {
  count            = var.enable_codedeploy ? 1 : 0
  compute_platform = "Lambda"
  name             = "meridian-orders-lambda"
}

resource "aws_codedeploy_deployment_group" "orders_api" {
  count                  = var.enable_codedeploy ? 1 : 0
  app_name               = aws_codedeploy_app.orders_lambda[0].name
  deployment_group_name  = "meridian-orders-api-live"
  service_role_arn       = aws_iam_role.codedeploy_lambda[0].arn
  deployment_config_name = "CodeDeployDefault.LambdaCanary10Percent5Minutes"

  deployment_style {
    deployment_option = "WITH_TRAFFIC_CONTROL"
    deployment_type   = "BLUE_GREEN"
  }

  auto_rollback_configuration {
    enabled = true
    events  = ["DEPLOYMENT_FAILURE", "DEPLOYMENT_STOP_ON_ALARM"]
  }

  alarm_configuration {
    enabled = true
    alarms = [
      aws_cloudwatch_metric_alarm.orders_api_errors.alarm_name,
      aws_cloudwatch_metric_alarm.orders_api_p95_latency.alarm_name
    ]
  }
}

# ---------------------------------------------------------------------------
# CloudWatch Alarms -> SNS alerts topic
# ---------------------------------------------------------------------------
resource "aws_cloudwatch_metric_alarm" "orders_api_errors" {
  alarm_name          = "meridian-orders-api-errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 60
  statistic           = "Sum"
  threshold           = 1
  alarm_description   = "Orders API Lambda errors on live alias"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]

  dimensions = {
    FunctionName = aws_lambda_function.orders_api.function_name
    Resource     = "${aws_lambda_function.orders_api.function_name}:${aws_lambda_alias.orders_api_live.name}"
  }
}

resource "aws_cloudwatch_metric_alarm" "orders_api_p95_latency" {
  alarm_name          = "meridian-orders-api-p95-duration"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "Duration"
  namespace           = "AWS/Lambda"
  period              = 60
  extended_statistic  = "p95"
  threshold           = 2000
  alarm_description   = "Orders API Lambda p95 duration > 2000ms"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]

  dimensions = {
    FunctionName = aws_lambda_function.orders_api.function_name
    Resource     = "${aws_lambda_function.orders_api.function_name}:${aws_lambda_alias.orders_api_live.name}"
  }
}

resource "aws_cloudwatch_metric_alarm" "apigw_5xx" {
  alarm_name          = "meridian-apigw-5xx"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "5XXError"
  namespace           = "AWS/ApiGateway"
  period              = 60
  statistic           = "Sum"
  threshold           = 1
  alarm_description   = "Orders API Gateway 5XX errors"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]

  dimensions = {
    ApiName = aws_api_gateway_rest_api.orders.name
    Stage   = aws_api_gateway_stage.v1.stage_name
  }
}

resource "aws_cloudwatch_metric_alarm" "worker_errors" {
  alarm_name          = "meridian-orders-worker-errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 60
  statistic           = "Sum"
  threshold           = 1
  alarm_description   = "Orders Worker Lambda errors"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]

  dimensions = {
    FunctionName = aws_lambda_function.orders_worker.function_name
  }
}

resource "aws_cloudwatch_metric_alarm" "worker_dlq_depth" {
  alarm_name          = "meridian-worker-dlq-depth"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "ApproximateNumberOfMessagesVisible"
  namespace           = "AWS/SQS"
  period              = 60
  statistic           = "Maximum"
  threshold           = 0
  alarm_description   = "Orders Worker DLQ has messages"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]

  dimensions = {
    QueueName = aws_sqs_queue.worker_dlq.name
  }
}

resource "aws_cloudwatch_metric_alarm" "reporting_dlq_depth" {
  alarm_name          = "meridian-reporting-dlq-depth"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "ApproximateNumberOfMessagesVisible"
  namespace           = "AWS/SQS"
  period              = 60
  statistic           = "Maximum"
  threshold           = 0
  alarm_description   = "Orders Reporting DLQ has messages"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]

  dimensions = {
    QueueName = aws_sqs_queue.reporting_dlq.name
  }
}
