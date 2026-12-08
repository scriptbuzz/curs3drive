# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.
# The poc and prod folders configure these providers and call this module.

terraform {
  required_version = ">= 1.10"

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
