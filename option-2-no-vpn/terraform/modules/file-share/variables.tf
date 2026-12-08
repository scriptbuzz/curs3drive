# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.
# Settings of the file share module. The poc and prod folders set them for each environment.

variable "environment" {
  description = "poc builds the proof of concept: a public subnet and one shared guest password. prod builds the production design: private subnets, sign-in with each person's own account, a customer managed KMS key, logs and alarms."
  type        = string

  validation {
    condition     = contains(["poc", "prod"], var.environment)
    error_message = "Use poc or prod."
  }
}

variable "name" {
  description = "Prefix for every AWS resource. It differs from option 1's prefix, so both options can run in one account."
  type        = string
}

variable "region" {
  description = "AWS Region for the gateway, the bucket and Verified Access. The endpoint script and the output commands use it."
  type        = string
}

variable "aws_profile" {
  description = "AWS CLI profile that the endpoint script and the output commands use. Null uses the default credentials."
  type        = string
  default     = null
}

variable "vpc_cidr" {
  description = "Address range of this option's own VPC. It must not overlap the Azure network that hosts Microsoft Entra Domain Services."
  type        = string
}

variable "bucket_name" {
  description = "Name of the bucket that holds the workbooks. It must be globally unique."
  type        = string
}

# ------------------------------------------------------------
# Gateway
# ------------------------------------------------------------

variable "instance_type" {
  description = "EC2 instance type for the gateway. AWS requires at least 4 vCPUs and 16 GB of memory."
  type        = string
}

variable "cache_size_gib" {
  description = "Size of the gateway's cache disk in GiB. AWS requires at least 150 GiB."
  type        = number

  validation {
    condition     = var.cache_size_gib >= 150
    error_message = "The cache disk must be at least 150 GiB."
  }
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

variable "require_imdsv2" {
  description = "Requires version 2 of the EC2 instance metadata service on the gateway. Turn it on only after a test shows that the gateway still works with it."
  type        = bool
  default     = false
}

variable "activation_cidrs" {
  description = "Address ranges that may reach the gateway on TCP port 80 for its one-time activation. In poc, the public IP of the computer that runs Terraform. In prod, the private range of the computer that runs Terraform. Set it to [] after the first successful apply."
  type        = list(string)
  default     = []
}

variable "activation_key" {
  description = "Activation key, for when Terraform cannot reach the gateway on TCP port 80 itself. Leave it empty to let Terraform activate the gateway."
  type        = string
  default     = ""
}

# ------------------------------------------------------------
# Who may connect through Verified Access
# ------------------------------------------------------------

variable "trust_provider" {
  description = "Where people sign in to open the connection. iam-identity-center uses IAM Identity Center. oidc uses Microsoft Entra ID directly and needs an Entra app registration."
  type        = string

  validation {
    condition     = contains(["iam-identity-center", "oidc"], var.trust_provider)
    error_message = "Use iam-identity-center or oidc."
  }
}

variable "allowed_emails" {
  description = "Email addresses that may connect, as the sign-in service reports them. Use it for a small test group. Leave it empty to use allowed_email_domain."
  type        = list(string)
  default     = []
}

variable "allowed_email_domain" {
  description = "Email domain that may connect, such as example.com. In prod, the Entra app registration decides who may sign in at all, through the Entra group assigned to it."
  type        = string
  default     = ""
}

variable "entra_tenant_id" {
  description = "Microsoft Entra tenant ID. Needed when trust_provider is oidc."
  type        = string
  default     = ""
}

variable "entra_client_id" {
  description = "Application (client) ID of the Entra app registration. Needed when trust_provider is oidc."
  type        = string
  default     = ""
}

variable "entra_client_secret" {
  description = "Client secret of the Entra app registration. Needed when trust_provider is oidc. Set it in the shell, never in a file."
  type        = string
  sensitive   = true
  default     = ""
}

variable "fips_enabled" {
  description = "Turns on FIPS mode for the Verified Access instance. It has not been tested."
  type        = bool
  default     = false
}

# ------------------------------------------------------------
# Production only: Microsoft Entra Domain Services and the Azure network
# ------------------------------------------------------------

variable "active_directory" {
  description = "The managed domain of Microsoft Entra Domain Services, which the gateway joins in prod so that each person opens the drive with their own Entra account. username is an account in the AAD DC Administrators group. user_groups may use the share, and admin_groups may also change its folder permissions."
  type = object({
    domain_name         = string
    domain_controllers  = list(string)
    username            = string
    organizational_unit = optional(string)
    user_groups         = list(string)
    admin_groups        = optional(list(string), [])
  })
  default = null
}

variable "active_directory_password" {
  description = "Password of the active_directory username. Set it in the shell, never in a file."
  type        = string
  sensitive   = true
  default     = ""
}

variable "azure_network" {
  description = "The Azure network that hosts Microsoft Entra Domain Services in prod. The gateway reaches the domain controllers through a Site-to-Site VPN to the Azure VPN gateway at vpn_gateway_ip."
  type = object({
    vpn_gateway_ip = string
    cidr           = string
  })
  default = null
}

# ------------------------------------------------------------
# Production only: logs and alarms
# ------------------------------------------------------------

variable "log_retention_days" {
  description = "How long CloudWatch keeps the logs, in days."
  type        = number
  default     = 365
}

variable "alarm_email" {
  description = "Email address that receives the CloudWatch alarms in prod. AWS sends a confirmation email that must be accepted."
  type        = string
  default     = ""
}
