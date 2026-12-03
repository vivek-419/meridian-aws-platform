variable "region" {
  description = "AWS region for all Meridian resources"
  type        = string
  default     = "us-east-1"
}

variable "env" {
  description = "Environment name"
  type        = string
  default     = "shared"
}

variable "owner" {
  description = "Owner tag value"
  type        = string
  default     = "vivek-419"
}

variable "cost_center" {
  description = "Cost center tag value"
  type        = string
  default     = "meridian-demo"
}

variable "github_repo" {
  description = "GitHub repository in owner/repo format for OIDC trust policies"
  type        = string
  default     = "vivek-419/meridian-aws-platform"
}

variable "alert_emails" {
  description = "Email addresses to receive AWS Budgets alerts ($10, $25, $40)"
  type        = list(string)
}

variable "create_github_oidc_provider" {
  description = "Set to false if the GitHub Actions OIDC provider already exists in this AWS account"
  type        = bool
  default     = true
}
