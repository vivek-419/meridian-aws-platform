data "archive_file" "analyst" {
  type        = "zip"
  source_dir  = "${path.module}/../../services/incident-analyst"
  output_path = "${path.module}/.build/incident-analyst.zip"
  excludes    = ["evals", "__pycache__", ".pytest_cache", "requirements-dev.txt"]
}

resource "aws_dynamodb_table" "analyst_dedupe" {
  name         = "meridian-analyst-dedupe"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "alarm_name"

  attribute {
    name = "alarm_name"
    type = "S"
  }

  ttl {
    attribute_name = "expires_at"
    enabled        = true
  }

  server_side_encryption {
    enabled     = true
    kms_key_arn = local.kms_key_arn
  }
}

resource "aws_cloudwatch_log_group" "analyst" {
  name              = "/aws/lambda/meridian-incident-analyst"
  retention_in_days = 3
  kms_key_id        = local.kms_key_arn
}

resource "aws_security_group" "analyst" {
  name        = "meridian-analyst-sg"
  description = "AI Incident Analyst Lambda in private subnets"
  vpc_id      = aws_vpc.main.id

  egress {
    description = "Allow Prometheus/Loki and NAT egress to Bedrock"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

data "aws_iam_policy_document" "analyst_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "analyst" {
  name               = "meridian-incident-analyst"
  assume_role_policy = data.aws_iam_policy_document.analyst_assume.json
}

resource "aws_iam_role_policy_attachment" "analyst_vpc" {
  role       = aws_iam_role.analyst.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

data "aws_iam_policy_document" "analyst_policy" {
  statement {
    sid    = "ReadOnlyTelemetry"
    effect = "Allow"
    actions = [
      "logs:StartQuery",
      "logs:GetQueryResults",
      "cloudwatch:GetMetricStatistics",
      "cloudwatch:DescribeAlarmHistory",
      "ecs:DescribeServices",
      "codedeploy:ListDeployments"
    ]
    #checkov:skip=CKV_AWS_356:Read-only telemetry APIs require wildcard resource
    resources = ["*"]
  }

  statement {
    sid       = "BedrockInvoke"
    effect    = "Allow"
    actions   = ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream"]
    resources = ["arn:aws:bedrock:${var.region}::foundation-model/${var.analyst_model_id}"]
  }

  statement {
    sid       = "ArtifactsPutRCA"
    effect    = "Allow"
    actions   = ["s3:PutObject"]
    resources = ["${data.terraform_remote_state.foundation.outputs.artifacts_bucket_arn}/rca/*"]
  }

  statement {
    sid       = "DedupeTable"
    effect    = "Allow"
    actions   = ["dynamodb:PutItem", "dynamodb:GetItem"]
    resources = [aws_dynamodb_table.analyst_dedupe.arn]
  }

  statement {
    sid       = "PublishRCA"
    effect    = "Allow"
    actions   = ["sns:Publish"]
    resources = [local.alerts_topic_arn]
  }

  statement {
    sid       = "KMSData"
    effect    = "Allow"
    actions   = ["kms:Decrypt", "kms:GenerateDataKey"]
    resources = [local.kms_key_arn]
  }
}

resource "aws_iam_role_policy" "analyst" {
  name   = "meridian-analyst-readonly"
  role   = aws_iam_role.analyst.id
  policy = data.aws_iam_policy_document.analyst_policy.json
}

#checkov:skip=CKV_AWS_115:Starter account Lambda concurrency quota is 10
#checkov:skip=CKV_AWS_116:DLQ omitted on async alert analyzer
#checkov:skip=CKV_AWS_173:Env vars contain non-secret config only
#checkov:skip=CKV_AWS_272:Code signing omitted for demo deployment speed
resource "aws_lambda_function" "analyst" {
  function_name    = "meridian-incident-analyst"
  role             = aws_iam_role.analyst.arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.12"
  filename         = data.archive_file.analyst.output_path
  source_code_hash = data.archive_file.analyst.output_base64sha256
  timeout          = 60
  memory_size      = 512

  vpc_config {
    subnet_ids         = aws_subnet.private[*].id
    security_group_ids = [aws_security_group.analyst.id]
  }

  environment {
    variables = {
      LLM_PROVIDER      = "bedrock"
      LLM_MODEL_ID      = var.analyst_model_id
      ARTIFACTS_BUCKET  = data.terraform_remote_state.foundation.outputs.artifacts_bucket_name
      DEDUPE_TABLE      = aws_dynamodb_table.analyst_dedupe.name
      RCA_SNS_TOPIC_ARN = local.alerts_topic_arn
      ECS_CLUSTER       = aws_ecs_cluster.main.name
      PROMETHEUS_URL    = "http://${aws_instance.monitoring.private_ip}:9090"
      LOKI_URL          = "http://${aws_instance.monitoring.private_ip}:3100"
    }
  }

  depends_on = [aws_cloudwatch_log_group.analyst]
}

resource "aws_lambda_permission" "analyst_sns" {
  statement_id  = "AllowSNSInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.analyst.function_name
  principal     = "sns.amazonaws.com"
  source_arn    = local.alerts_topic_arn
}

resource "aws_sns_topic_subscription" "analyst" {
  topic_arn = local.alerts_topic_arn
  protocol  = "lambda"
  endpoint  = aws_lambda_function.analyst.arn
}
