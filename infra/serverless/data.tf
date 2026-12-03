data "terraform_remote_state" "foundation" {
  backend = "s3"
  config = {
    bucket = "meridian-tfstate-431182550599-us-east-1"
    key    = "foundation/terraform.tfstate"
    region = "us-east-1"
  }
}

locals {
  kms_key_arn           = data.terraform_remote_state.foundation.outputs.kms_data_key_arn
  cognito_user_pool_arn = data.terraform_remote_state.foundation.outputs.cognito_user_pool_arn
}
