# ---------------------------------------------------------------------------
# SNS Topics: order-events & alerts
# ---------------------------------------------------------------------------
resource "aws_sns_topic" "order_events" {
  name              = "meridian-order-events"
  kms_master_key_id = local.kms_key_arn
}

resource "aws_sns_topic" "alerts" {
  name              = "meridian-alerts"
  kms_master_key_id = local.kms_key_arn
}

resource "aws_sns_topic_subscription" "alerts_email" {
  for_each  = toset(var.alert_emails)
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = each.value
}

# ---------------------------------------------------------------------------
# SQS Queues & DLQs: worker + reporting
# ---------------------------------------------------------------------------
resource "aws_sqs_queue" "worker_dlq" {
  name                      = "meridian-orders-worker-dlq"
  message_retention_seconds = 1209600
  kms_master_key_id         = local.kms_key_arn
}

resource "aws_sqs_queue" "worker" {
  name                       = "meridian-orders-worker"
  visibility_timeout_seconds = 60
  message_retention_seconds  = 345600
  kms_master_key_id          = local.kms_key_arn

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.worker_dlq.arn
    maxReceiveCount     = 3
  })
}

resource "aws_sqs_queue" "reporting_dlq" {
  name                      = "meridian-orders-reporting-dlq"
  message_retention_seconds = 1209600
  kms_master_key_id         = local.kms_key_arn
}

resource "aws_sqs_queue" "reporting" {
  name                       = "meridian-orders-reporting"
  visibility_timeout_seconds = 60
  message_retention_seconds  = 345600
  kms_master_key_id          = local.kms_key_arn

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.reporting_dlq.arn
    maxReceiveCount     = 3
  })
}

data "aws_iam_policy_document" "sqs_from_sns" {
  for_each = {
    worker    = aws_sqs_queue.worker.arn
    reporting = aws_sqs_queue.reporting.arn
  }

  statement {
    sid     = "AllowSNSPublish"
    effect  = "Allow"
    actions = ["sqs:SendMessage"]
    principals {
      type        = "Service"
      identifiers = ["sns.amazonaws.com"]
    }
    resources = [each.value]
    condition {
      test     = "ArnEquals"
      variable = "aws:SourceArn"
      values   = [aws_sns_topic.order_events.arn]
    }
  }
}

resource "aws_sqs_queue_policy" "worker" {
  queue_url = aws_sqs_queue.worker.id
  policy    = data.aws_iam_policy_document.sqs_from_sns["worker"].json
}

resource "aws_sqs_queue_policy" "reporting" {
  queue_url = aws_sqs_queue.reporting.id
  policy    = data.aws_iam_policy_document.sqs_from_sns["reporting"].json
}

resource "aws_sns_topic_subscription" "worker" {
  topic_arn = aws_sns_topic.order_events.arn
  protocol  = "sqs"
  endpoint  = aws_sqs_queue.worker.arn
}

resource "aws_sns_topic_subscription" "reporting" {
  topic_arn = aws_sns_topic.order_events.arn
  protocol  = "sqs"
  endpoint  = aws_sqs_queue.reporting.arn
}
