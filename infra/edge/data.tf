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

data "terraform_remote_state" "runtime" {
  backend = "s3"
  config = {
    bucket = "meridian-tfstate-431182550599-us-east-1"
    key    = "runtime/terraform.tfstate"
    region = "us-east-1"
  }
}

data "aws_secretsmanager_secret_version" "origin_verify" {
  secret_id = data.terraform_remote_state.runtime.outputs.origin_verify_secret_arn
}

data "aws_cloudfront_cache_policy" "caching_optimized" {
  name = "Managed-CachingOptimized"
}

data "aws_cloudfront_cache_policy" "caching_disabled" {
  name = "Managed-CachingDisabled"
}

data "aws_cloudfront_origin_request_policy" "all_viewer_except_host" {
  name = "Managed-AllViewerExceptHostHeader"
}

locals {
  frontend_bucket_id     = data.terraform_remote_state.foundation.outputs.frontend_bucket_name
  frontend_bucket_arn    = data.terraform_remote_state.foundation.outputs.frontend_bucket_arn
  frontend_bucket_domain = data.terraform_remote_state.foundation.outputs.frontend_bucket_regional_domain_name
  route53_zone_id        = try(data.terraform_remote_state.foundation.outputs.route53_zone_id, null)
  acm_app_cert_arn       = try(data.terraform_remote_state.foundation.outputs.acm_app_certificate_arn, null)
  acm_origin_cert_arn    = try(data.terraform_remote_state.foundation.outputs.acm_origin_certificate_arn, null)
  apigw_domain           = data.terraform_remote_state.serverless.outputs.api_gateway_domain_name
  alerts_topic_arn       = data.terraform_remote_state.serverless.outputs.alerts_topic_arn
  alb_origin_domain      = data.terraform_remote_state.runtime.outputs.alb_origin_domain
  origin_verify_secret   = data.aws_secretsmanager_secret_version.origin_verify.secret_string
}
