terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0, < 7.0"
    }
  }

  # backend "s3" {
  #   bucket       = "carvimat-terraform-state"
  #   key          = "api-gateway/terraform.tfstate"
  #   region       = "sa-east-1"
  #   use_lockfile = true
  # }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = merge({
      Project   = var.project
      ManagedBy = "terraform"
      Repo      = "carvimat-api-gateway"
    }, var.tags)
  }
}
