output "orders_table_name" {
  description = "DynamoDB orders table name"
  value       = aws_dynamodb_table.orders.name
}

output "order_events_topic_arn" {
  description = "SNS topic ARN for order.created events"
  value       = aws_sns_topic.order_events.arn
}

output "alerts_topic_arn" {
  description = "SNS topic ARN for platform alerts"
  value       = aws_sns_topic.alerts.arn
}

output "reporting_queue_url" {
  description = "SQS queue URL for ECS reporting consumer"
  value       = aws_sqs_queue.reporting.url
}

output "reporting_queue_arn" {
  description = "SQS queue ARN for ECS reporting consumer"
  value       = aws_sqs_queue.reporting.arn
}

output "api_gateway_id" {
  description = "REST API Gateway ID"
  value       = aws_api_gateway_rest_api.orders.id
}

output "api_gateway_stage_arn" {
  description = "REST API Gateway stage ARN (for WAF association)"
  value       = aws_api_gateway_stage.v1.arn
}

output "api_gateway_invoke_url" {
  description = "REST API Gateway invoke URL"
  value       = aws_api_gateway_stage.v1.invoke_url
}

output "api_gateway_domain_name" {
  description = "Regional API Gateway domain name for CloudFront origin"
  value       = "${aws_api_gateway_rest_api.orders.id}.execute-api.${var.region}.amazonaws.com"
}

output "orders_api_function_name" {
  description = "Orders API Lambda function name"
  value       = aws_lambda_function.orders_api.function_name
}

output "codedeploy_app_name" {
  description = "CodeDeploy application name for Orders Lambda (null if disabled)"
  value       = var.enable_codedeploy ? aws_codedeploy_app.orders_lambda[0].name : null
}

output "codedeploy_deployment_group_name" {
  description = "CodeDeploy deployment group name for Orders API Lambda (null if disabled)"
  value       = var.enable_codedeploy ? aws_codedeploy_deployment_group.orders_api[0].deployment_group_name : null
}
