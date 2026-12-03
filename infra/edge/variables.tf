variable "region" {
  description = "AWS region"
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

variable "domain_name" {
  description = "Root domain name (leave empty if using default cloudfront.net URL)"
  type        = string
  default     = ""
}
