# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.
# Proof of concept: a public subnet, one shared guest password, and a test bucket that is
# deleted with all its files on removal.

module "file_share" {
  source = "../modules/file-share"

  environment = "poc"
  name        = var.name
  region      = var.region
  aws_profile = var.aws_profile
  vpc_cidr    = var.vpc_cidr
  bucket_name = var.bucket_name

  instance_type    = var.instance_type
  cache_size_gib   = 150
  cache_disk_path  = var.cache_disk_path
  gateway_timezone = var.gateway_timezone
  activation_cidrs = var.activation_cidrs

  trust_provider       = var.trust_provider
  allowed_emails       = var.allowed_emails
  allowed_email_domain = var.allowed_email_domain
  entra_tenant_id      = var.entra_tenant_id
  entra_client_id      = var.entra_client_id
  entra_client_secret  = var.entra_client_secret
  fips_enabled         = var.fips_enabled
}
