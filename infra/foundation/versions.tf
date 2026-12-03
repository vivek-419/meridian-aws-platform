terraform {
  required_version = ">= 1.10.0, < 2.0.0"

  backend "s3" {
    bucket       = "meridian-tfstate-431182550599-us-east-1"
    key          = "foundation/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.95"
    }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project    = "meridian"
      Env        = var.env
      Stack      = "foundation"
      Owner      = var.owner
      CostCenter = var.cost_center
    }
  }
}
