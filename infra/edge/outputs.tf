output "cloudfront_distribution_id" {
  description = "CloudFront distribution ID"
  value       = aws_cloudfront_distribution.main.id
}

output "cloudfront_domain_name" {
  description = "CloudFront domain name"
  value       = aws_cloudfront_distribution.main.domain_name
}

output "app_url" {
  description = "Public HTTPS URL for Meridian"
  value       = local.acm_app_cert_arn != null && var.domain_name != "" ? "https://app.${var.domain_name}" : "https://${aws_cloudfront_distribution.main.domain_name}"
}
