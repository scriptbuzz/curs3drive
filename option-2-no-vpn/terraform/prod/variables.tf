# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.
# Settings of the production environment. The module's variables.tf explains each one in full.

variable "aws_account_id" {
  description = "The production account, the only one Terraform may change. Never the organization's management account."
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
  default     = "cur-files"
}

variable "vpc_cidr" {
  description = "Address range of the VPC. It must not overlap the Azure network."
  type        = string
}

variable "bucket_name" {
  description = "Name of the bucket that holds the workbooks."
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type for the gateway."
  type        = string
  default     = "m5.2xlarge"
}

variable "cache_size_gib" {
  description = "Size of the cache disk in GiB, sized to about a month of working files."
  type        = number
  default     = 1024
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

variable "require_imdsv2" {
  description = "Requires version 2 of the EC2 instance metadata service. Turn it on after a test shows that the gateway still works with it."
  type        = bool
  default     = false
}

variable "activation_cidrs" {
  description = "Private address range of the computer that runs Terraform, for the one-time activation. Set it to [] after the first successful apply."
  type        = list(string)
  default     = []
}

variable "activation_key" {
  description = "Activation key, for when Terraform cannot reach the gateway on TCP port 80 itself."
  type        = string
  default     = ""
}

variable "allowed_email_domain" {
  description = "Email domain of the Billers' Entra accounts, such as example.com. The Entra group assigned to the app registration decides who may sign in."
  type        = string
}

variable "entra_tenant_id" {
  description = "Microsoft Entra tenant ID."
  type        = string
}

variable "entra_client_id" {
  description = "Application (client) ID of the Entra app registration for Verified Access."
  type        = string
}

variable "entra_client_secret" {
  description = "Client secret of the Entra app registration. Set it in the shell, never in a file."
  type        = string
  sensitive   = true
}

variable "fips_enabled" {
  description = "FIPS mode for Verified Access. Not tested."
  type        = bool
  default     = false
}

variable "active_directory" {
  description = "The Microsoft Entra Domain Services domain that the gateway joins, and the Entra groups that may use the share."
  type = object({
    domain_name         = string
    domain_controllers  = list(string)
    username            = string
    organizational_unit = optional(string)
    user_groups         = list(string)
    admin_groups        = optional(list(string), [])
  })
}

variable "active_directory_password" {
  description = "Password of the active_directory username. Set it in the shell, never in a file."
  type        = string
  sensitive   = true
}

variable "azure_network" {
  description = "The Azure VPN gateway's public IP address and the Azure network's address range."
  type = object({
    vpn_gateway_ip = string
    cidr           = string
  })
}

variable "log_retention_days" {
  description = "How long CloudWatch keeps the logs, in days."
  type        = number
  default     = 365
}

variable "alarm_email" {
  description = "Email address that receives the alarms."
  type        = string
}
