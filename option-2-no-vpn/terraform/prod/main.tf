# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.
# Production: private subnets with no internet access, each person's own Entra account for the
# connection and the drive, a customer managed KMS key, logs and alarms.

module "file_share" {
  source = "../modules/file-share"

  environment = "prod"
  name        = var.name
  region      = var.region
  aws_profile = var.aws_profile
  vpc_cidr    = var.vpc_cidr
  bucket_name = var.bucket_name

  instance_type    = var.instance_type
  cache_size_gib   = var.cache_size_gib
  cache_disk_path  = var.cache_disk_path
  gateway_timezone = var.gateway_timezone
  require_imdsv2   = var.require_imdsv2
  activation_cidrs = var.activation_cidrs
  activation_key   = var.activation_key

  trust_provider       = "oidc"
  allowed_email_domain = var.allowed_email_domain
  entra_tenant_id      = var.entra_tenant_id
  entra_client_id      = var.entra_client_id
  entra_client_secret  = var.entra_client_secret
  fips_enabled         = var.fips_enabled

  active_directory          = var.active_directory
  active_directory_password = var.active_directory_password
  azure_network             = var.azure_network

  log_retention_days = var.log_retention_days
  alarm_email        = var.alarm_email
}
