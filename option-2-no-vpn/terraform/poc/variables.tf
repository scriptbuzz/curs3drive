# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.
# Settings of the proof-of-concept environment. The module's variables.tf explains each one in full.

variable "aws_account_id" {
  description = "The proof-of-concept account, the only one Terraform may change. Never the organization's management account."
  type        = string
}

variable "aws_profile" {
  description = "AWS CLI profile used to run Terraform. Null uses the default credentials."
  type        = string
  default     = null
}

variable "region" {
  description = "AWS Region."
  type        = string
  default     = "us-east-1"
}

variable "name" {
  description = "Prefix for every AWS resource."
  type        = string
  default     = "cur-no-vpn"
}

variable "vpc_cidr" {
  description = "Address range of the VPC. It differs from option 1's 10.40.0.0/16."
  type        = string
  default     = "10.60.0.0/16"
}

variable "bucket_name" {
  description = "Name of the new, empty test bucket. It is deleted with all its files on removal."
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type for the gateway."
  type        = string
  default     = "m5.xlarge"
}

variable "cache_disk_path" {
  description = "Path under which the gateway reports the cache disk."
  type        = string
  default     = "/dev/nvme1n1"
}

variable "gateway_timezone" {
  description = "Time zone for the gateway's maintenance window."
  type        = string
  default     = "GMT-5:00"
}

variable "activation_cidrs" {
  description = "Public IP range of the computer that runs Terraform, for the one-time activation. Set it to [] after the first successful apply."
  type        = list(string)
  default     = []
}

variable "trust_provider" {
  description = "iam-identity-center or oidc, which is Microsoft Entra ID directly."
  type        = string
  default     = "iam-identity-center"
}

variable "allowed_emails" {
  description = "Email addresses that may connect."
  type        = list(string)
  default     = []
}

variable "allowed_email_domain" {
  description = "Email domain that may connect, used when allowed_emails is empty."
  type        = string
  default     = ""
}

variable "entra_tenant_id" {
  description = "Entra tenant ID, for trust_provider oidc."
  type        = string
  default     = ""
}

variable "entra_client_id" {
  description = "Entra app registration's client ID, for trust_provider oidc."
  type        = string
  default     = ""
}

variable "entra_client_secret" {
  description = "Entra app registration's client secret, for trust_provider oidc. Set it in the shell."
  type        = string
  sensitive   = true
  default     = ""
}

variable "fips_enabled" {
  description = "FIPS mode for Verified Access. Not tested."
  type        = bool
  default     = false
}
