data "archive_file" "orders_lambda" {
  type        = "zip"
  source_dir  = "${path.module}/../../services/orders-lambda"
  output_path = "${path.module}/.build/orders-lambda.zip"
  excludes    = ["tests", "__pycache__", ".pytest_cache", "requirements-dev.txt"]
}

# ---------------------------------------------------------------------------
# CloudWatch Log Groups (3-day retention per cost guardrail)
# ---------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "orders_api" {
  name              = "/aws/lambda/meridian-orders-api"
  retention_in_days = 3
  kms_key_id        = local.kms_key_arn
}

resource "aws_cloudwatch_log_group" "orders_worker" {
  name              = "/aws/lambda/meridian-orders-worker"
  retention_in_days = 3
  kms_key_id        = local.kms_key_arn
}

# ---------------------------------------------------------------------------
# IAM Roles (Least Privilege)
# ---------------------------------------------------------------------------
data "aws_iam_policy_document" "lambda_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "orders_api" {
  name               = "meridian-orders-api-lambda"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json
}

data "aws_iam_policy_document" "orders_api" {
  statement {
    sid    = "Logs"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = ["${aws_cloudwatch_log_group.orders_api.arn}:*"]
  }

  statement {
    sid    = "DynamoDBOrders"
    effect = "Allow"
    actions = [
      "dynamodb:PutItem",
      "dynamodb:GetItem",
      "dynamodb:Query"
    ]
    resources = [
      aws_dynamodb_table.orders.arn,
      "${aws_dynamodb_table.orders.arn}/index/user_sub-index"
    ]
  }

  statement {
    sid       = "PublishOrderEvents"
    effect    = "Allow"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.order_events.arn]
  }

  statement {
    sid    = "KMSData"
    effect = "Allow"
    actions = [
      "kms:Decrypt",
      "kms:GenerateDataKey"
    ]
    resources = [local.kms_key_arn]
  }
}

resource "aws_iam_role_policy" "orders_api" {
  name   = "meridian-orders-api-policy"
  role   = aws_iam_role.orders_api.id
  policy = data.aws_iam_policy_document.orders_api.json
}

resource "aws_iam_role" "orders_worker" {
  name               = "meridian-orders-worker-lambda"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json
}

data "aws_iam_policy_document" "orders_worker" {
  statement {
    sid    = "Logs"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = ["${aws_cloudwatch_log_group.orders_worker.arn}:*"]
  }

  statement {
    sid    = "SQSWorkerQueue"
    effect = "Allow"
    actions = [
      "sqs:ReceiveMessage",
      "sqs:DeleteMessage",
      "sqs:GetQueueAttributes"
    ]
    resources = [aws_sqs_queue.worker.arn]
  }

  statement {
    sid       = "UpdateOrderStatus"
    effect    = "Allow"
    actions   = ["dynamodb:UpdateItem"]
    resources = [aws_dynamodb_table.orders.arn]
  }

  statement {
    sid    = "KMSData"
    effect = "Allow"
    actions = [
      "kms:Decrypt",
      "kms:GenerateDataKey"
    ]
    resources = [local.kms_key_arn]
  }
}

resource "aws_iam_role_policy" "orders_worker" {
  name   = "meridian-orders-worker-policy"
  role   = aws_iam_role.orders_worker.id
  policy = data.aws_iam_policy_document.orders_worker.json
}

# ---------------------------------------------------------------------------
# Lambda Functions + Published Versions + `live` Aliases
# ---------------------------------------------------------------------------
#checkov:skip=CKV_AWS_115:Reserved concurrency explicitly configured
#checkov:skip=CKV_AWS_116:DLQ not applicable to synchronous API Gateway Lambda
#checkov:skip=CKV_AWS_117:Lambda runs outside VPC to avoid interface endpoint / NAT costs
#checkov:skip=CKV_AWS_50:X-Ray off by default per cost guardrail
#checkov:skip=CKV_AWS_173:Env vars contain non-secret resource names/ARNs only
#checkov:skip=CKV_AWS_272:Code signing omitted for demo deployment speed
resource "aws_lambda_function" "orders_api" {
  function_name                  = "meridian-orders-api"
  role                           = aws_iam_role.orders_api.arn
  handler                        = "handler.lambda_handler"
  runtime                        = "python3.12"
  filename                       = data.archive_file.orders_lambda.output_path
  source_code_hash               = data.archive_file.orders_lambda.output_base64sha256
  timeout                        = 10
  memory_size                    = 256
  reserved_concurrent_executions = var.lambda_reserved_concurrency
  publish                        = true

  environment {
    variables = {
      ORDERS_TABLE           = aws_dynamodb_table.orders.name
      ORDER_EVENTS_TOPIC_ARN = aws_sns_topic.order_events.arn
      LOG_LEVEL              = "INFO"
    }
  }

  depends_on = [aws_cloudwatch_log_group.orders_api]
}

resource "aws_lambda_alias" "orders_api_live" {
  name             = "live"
  function_name    = aws_lambda_function.orders_api.function_name
  function_version = aws_lambda_function.orders_api.version

  lifecycle {
    ignore_changes = [function_version, routing_config]
  }
}

#checkov:skip=CKV_AWS_115:Reserved concurrency configurable; starter AWS accounts have quota of 10
#checkov:skip=CKV_AWS_116:SQS source queue has a dedicated DLQ configured
#checkov:skip=CKV_AWS_117:Lambda runs outside VPC to avoid interface endpoint / NAT costs
#checkov:skip=CKV_AWS_50:X-Ray off by default per cost guardrail
#checkov:skip=CKV_AWS_173:Env vars contain non-secret resource names only
#checkov:skip=CKV_AWS_272:Code signing omitted for demo deployment speed
resource "aws_lambda_function" "orders_worker" {
  function_name                  = "meridian-orders-worker"
  role                           = aws_iam_role.orders_worker.arn
  handler                        = "worker.lambda_handler"
  runtime                        = "python3.12"
  filename                       = data.archive_file.orders_lambda.output_path
  source_code_hash               = data.archive_file.orders_lambda.output_base64sha256
  timeout                        = 30
  memory_size                    = 256
  reserved_concurrent_executions = var.lambda_reserved_concurrency
  publish                        = true

  environment {
    variables = {
      ORDERS_TABLE = aws_dynamodb_table.orders.name
      LOG_LEVEL    = "INFO"
    }
  }

  depends_on = [aws_cloudwatch_log_group.orders_worker]
}

resource "aws_lambda_alias" "orders_worker_live" {
  name             = "live"
  function_name    = aws_lambda_function.orders_worker.function_name
  function_version = aws_lambda_function.orders_worker.version
}

resource "aws_lambda_event_source_mapping" "orders_worker_sqs" {
  event_source_arn        = aws_sqs_queue.worker.arn
  function_name           = aws_lambda_alias.orders_worker_live.arn
  batch_size              = 10
  function_response_types = ["ReportBatchItemFailures"]
}
