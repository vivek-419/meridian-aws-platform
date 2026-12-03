data "aws_ec2_managed_prefix_list" "cloudfront" {
  name = "com.amazonaws.global.cloudfront.origin-facing"
}

data "terraform_remote_state" "foundation" {
  backend = "s3"
  config = {
    bucket = "meridian-tfstate-431182550599-us-east-1"
    key    = "foundation/terraform.tfstate"
    region = "us-east-1"
  }
}

data "terraform_remote_state" "serverless" {
  backend = "s3"
  config = {
    bucket = "meridian-tfstate-431182550599-us-east-1"
    key    = "serverless/terraform.tfstate"
    region = "us-east-1"
  }
}

locals {
  kms_key_arn           = data.terraform_remote_state.foundation.outputs.kms_data_key_arn
  logs_bucket_arn       = data.terraform_remote_state.foundation.outputs.logs_bucket_arn
  ecr_api_url           = data.terraform_remote_state.foundation.outputs.ecr_api_repository_url
  cognito_user_pool_id  = data.terraform_remote_state.foundation.outputs.cognito_user_pool_id
  cognito_spa_client_id = data.terraform_remote_state.foundation.outputs.cognito_spa_client_id
  route53_zone_id       = try(data.terraform_remote_state.foundation.outputs.route53_zone_id, null)
  acm_origin_cert_arn   = try(data.terraform_remote_state.foundation.outputs.acm_origin_certificate_arn, null)
  reporting_queue_url   = data.terraform_remote_state.serverless.outputs.reporting_queue_url
  reporting_queue_arn   = data.terraform_remote_state.serverless.outputs.reporting_queue_arn
  alerts_topic_arn      = data.terraform_remote_state.serverless.outputs.alerts_topic_arn
  api_gateway_stage_arn = data.terraform_remote_state.serverless.outputs.api_gateway_stage_arn
  azs                   = ["${var.region}a", "${var.region}b"]
}
