# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.
# Option 2 of curs3drive: no VPN. Separate from option 1 in the repository root.

terraform {
  required_version = ">= 1.6"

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

  # Terraform stops before any change if the signed-in account is not this one.
  allowed_account_ids = var.aws_account_id == null ? null : [var.aws_account_id]

  # Every resource carries these tags, so the removal check can find anything left behind.
  default_tags {
    tags = {
      Project    = var.name
      Experiment = "verified-access"
    }
  }
}
