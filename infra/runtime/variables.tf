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

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
  default     = "10.0.0.0/16"
}

variable "enable_codedeploy" {
  description = "Use CodeDeploy blue/green for ECS (requires CodeDeploy service subscription)"
  type        = bool
  default     = false
}

variable "api_image_tag" {
  description = "Docker image tag in ECR for meridian-api"
  type        = string
  default     = "latest"
}

variable "analyst_model_id" {
  description = "Bedrock model ID for AI Incident Analyst"
  type        = string
  default     = "anthropic.claude-3-5-sonnet-20241022-v2:0"
}
