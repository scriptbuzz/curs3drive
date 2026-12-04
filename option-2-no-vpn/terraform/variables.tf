# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.

variable "name" {
  description = "Prefix for every AWS resource. It differs from option 1's prefix, so both options can run in one account."
  type        = string
  default     = "cur-no-vpn"
}

variable "region" {
  description = "AWS Region for the gateway, the bucket and Verified Access."
  type        = string
  default     = "us-east-1"
}

variable "aws_profile" {
  description = "AWS CLI profile used to run Terraform. Leave null to use the default credentials."
  type        = string
  default     = null
}

variable "aws_account_id" {
  description = "The only AWS account ID that Terraform may change. Set it to the proof-of-concept account, never the organization's management account."
  type        = string
  default     = null
}

variable "vpc_cidr" {
  description = "Address range of this option's own VPC. It differs from option 1's 10.40.0.0/16."
  type        = string
  default     = "10.60.0.0/16"
}

variable "bucket_name" {
  description = "Name of the new, empty test bucket. It must be globally unique. The bucket and every file in it are deleted on removal."
  type        = string
}

variable "activation_cidrs" {
  description = "Public IP range of the machine that runs Terraform, for the one-time gateway activation on TCP port 80. Set it to [] after the first successful apply."
  type        = list(string)
  default     = []
}

variable "allowed_emails" {
  description = "Email addresses of the people allowed through Verified Access, as the sign-in service reports them."
  type        = list(string)

  validation {
    condition     = length(var.allowed_emails) > 0
    error_message = "List at least one email address."
  }
}

variable "trust_provider" {
  description = "Where users sign in. iam-identity-center uses the AWS sign-in that is already federated with Entra ID. oidc talks to Entra ID directly and needs an Entra app registration."
  type        = string
  default     = "iam-identity-center"

  validation {
    condition     = contains(["iam-identity-center", "oidc"], var.trust_provider)
    error_message = "Use iam-identity-center or oidc."
  }
}

variable "entra_tenant_id" {
  description = "Entra tenant ID. Needed only when trust_provider is oidc."
  type        = string
  default     = ""
}

variable "entra_client_id" {
  description = "Application (client) ID of the Entra app registration. Needed only when trust_provider is oidc."
  type        = string
  default     = ""
}

variable "entra_client_secret" {
  description = "Client secret of the Entra app registration. Needed only when trust_provider is oidc. Set it in the shell, never in a file."
  type        = string
  sensitive   = true
  default     = ""
}

variable "fips_enabled" {
  description = "Turns on FIPS mode for the Verified Access instance. AWS does not say whether TCP connections support it, and it has not been tested."
  type        = bool
  default     = false
}

variable "instance_type" {
  description = "EC2 instance type for the gateway. AWS requires at least 4 vCPUs and 16 GB of memory."
  type        = string
  default     = "m5.xlarge"
}

variable "cache_disk_path" {
  description = "Path under which the gateway reports the cache disk. On current EC2 instance types it is /dev/nvme1n1."
  type        = string
  default     = "/dev/nvme1n1"
}

variable "gateway_timezone" {
  description = "Time zone for the gateway's maintenance window, in the format GMT-5:00."
  type        = string
  default     = "GMT-5:00"
}
