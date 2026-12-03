variable "region" {
  description = "AWS region for all Meridian resources"
  type        = string
  default     = "us-east-1"
}

variable "env" {
  description = "Environment name"
  type        = string
  default     = "prod"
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

variable "enable_custom_domain" {
  description = "Set to true when a custom domain is registered for Route53 and ACM certificates"
  type        = bool
  default     = false
}

variable "domain_name" {
  description = "Root domain name (required when enable_custom_domain = true)"
  type        = string
  default     = ""
}

variable "frontend_callback_urls" {
  description = "Allowed OAuth callback URLs for the Cognito SPA client"
  type        = list(string)
  default     = ["http://localhost:3000/callback"]
}

variable "frontend_logout_urls" {
  description = "Allowed OAuth logout URLs for the Cognito SPA client"
  type        = list(string)
  default     = ["http://localhost:3000"]
}
