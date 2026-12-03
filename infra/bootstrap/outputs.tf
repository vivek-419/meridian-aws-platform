output "tfstate_bucket_name" {
  description = "S3 bucket name for Terraform remote state"
  value       = aws_s3_bucket.tfstate.id
}

output "tfstate_bucket_arn" {
  description = "S3 bucket ARN for Terraform remote state"
  value       = aws_s3_bucket.tfstate.arn
}

output "github_oidc_provider_arn" {
  description = "ARN of the GitHub Actions OIDC provider"
  value       = local.github_oidc_provider_arn
}

output "gh_plan_role_arn" {
  description = "IAM role ARN for GitHub Actions PR plans"
  value       = aws_iam_role.gh_plan.arn
}

output "gh_deploy_role_arn" {
  description = "IAM role ARN for GitHub Actions deployments (main + production)"
  value       = aws_iam_role.gh_deploy.arn
}

output "gh_scan_role_arn" {
  description = "IAM role ARN for GitHub Actions Prowler security scans"
  value       = aws_iam_role.gh_scan.arn
}
