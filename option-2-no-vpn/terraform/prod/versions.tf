# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.
# Option 2 of curs3drive, production environment.
# Terraform keeps its state in an encrypted, versioned S3 bucket, with a lock file so that two
# people cannot change the environment at the same time. backend.hcl names the bucket.

terraform {
  required_version = ">= 1.10"

  backend "s3" {}

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "aws" {
  region  = var.region
  profile = var.aws_profile

  # Terraform stops before any change if the signed-in account is not the production account.
  allowed_account_ids = [var.aws_account_id]

  default_tags {
    tags = {
      Project     = var.name
      Environment = "prod"
    }
  }
}
