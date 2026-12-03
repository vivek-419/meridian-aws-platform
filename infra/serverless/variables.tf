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

variable "alert_emails" {
  description = "Optional email addresses to subscribe to the alerts SNS topic"
  type        = list(string)
  default     = []
}

variable "enable_codedeploy" {
  description = "Enable CodeDeploy canary deployments for Lambda (requires CodeDeploy service subscription)"
  type        = bool
  default     = false
}

variable "lambda_reserved_concurrency" {
  description = "Reserved concurrent executions (-1 for unreserved on accounts with starter quota of 10)"
  type        = number
  default     = -1
}
