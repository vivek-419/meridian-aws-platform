output "kms_data_key_arn" {
  description = "ARN of the shared Meridian data KMS key"
  value       = aws_kms_key.data.arn
}

output "kms_data_key_id" {
  description = "ID of the shared Meridian data KMS key"
  value       = aws_kms_key.data.key_id
}

output "frontend_bucket_name" {
  description = "Private S3 bucket name for the Next.js static frontend"
  value       = aws_s3_bucket.frontend.id
}

output "frontend_bucket_arn" {
  description = "Private S3 bucket ARN for the Next.js static frontend"
  value       = aws_s3_bucket.frontend.arn
}

output "frontend_bucket_regional_domain_name" {
  description = "Regional domain name of the frontend S3 bucket for CloudFront OAC"
  value       = aws_s3_bucket.frontend.bucket_regional_domain_name
}

output "logs_bucket_name" {
  description = "S3 bucket name for centralized logs"
  value       = aws_s3_bucket.logs.id
}

output "logs_bucket_arn" {
  description = "S3 bucket ARN for centralized logs"
  value       = aws_s3_bucket.logs.arn
}

output "artifacts_bucket_name" {
  description = "S3 bucket name for artifacts and RCA drafts"
  value       = aws_s3_bucket.artifacts.id
}

output "artifacts_bucket_arn" {
  description = "S3 bucket ARN for artifacts and RCA drafts"
  value       = aws_s3_bucket.artifacts.arn
}

output "ecr_api_repository_url" {
  description = "ECR repository URL for meridian-api"
  value       = aws_ecr_repository.repos["meridian-api"].repository_url
}

output "ecr_analyst_repository_url" {
  description = "ECR repository URL for meridian-analyst"
  value       = aws_ecr_repository.repos["meridian-analyst"].repository_url
}

output "cognito_user_pool_id" {
  description = "Cognito User Pool ID"
  value       = aws_cognito_user_pool.main.id
}

output "cognito_user_pool_arn" {
  description = "Cognito User Pool ARN"
  value       = aws_cognito_user_pool.main.arn
}

output "cognito_user_pool_endpoint" {
  description = "Cognito User Pool endpoint"
  value       = aws_cognito_user_pool.main.endpoint
}

output "cognito_spa_client_id" {
  description = "Cognito SPA App Client ID"
  value       = aws_cognito_user_pool_client.spa.id
}

output "cognito_domain" {
  description = "Cognito Hosted UI domain"
  value       = "https://${aws_cognito_user_pool_domain.main.domain}.auth.${var.region}.amazoncognito.com"
}

output "route53_zone_id" {
  description = "Route53 hosted zone ID (null if custom domain disabled)"
  value       = var.enable_custom_domain ? aws_route53_zone.main[0].zone_id : null
}

output "route53_name_servers" {
  description = "Route53 nameservers (empty if custom domain disabled)"
  value       = var.enable_custom_domain ? aws_route53_zone.main[0].name_servers : []
}

output "acm_app_certificate_arn" {
  description = "ACM certificate ARN for app.<domain> (null if custom domain disabled)"
  value       = var.enable_custom_domain ? aws_acm_certificate_validation.app[0].certificate_arn : null
}

output "acm_origin_certificate_arn" {
  description = "ACM certificate ARN for origin.<domain> (null if custom domain disabled)"
  value       = var.enable_custom_domain ? aws_acm_certificate_validation.origin[0].certificate_arn : null
}
