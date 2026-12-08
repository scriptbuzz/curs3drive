# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.

output "gateway_id" {
  description = "Gateway ID. In poc, Windows uses it as the domain part of the guest user name."
  value       = aws_storagegateway_gateway.this.gateway_id
}

output "smb_guest_password" {
  description = "poc only: the guest password for the share. Null in prod, where each person uses their own account."
  value       = local.poc ? random_password.smb_guest[0].result : null
  sensitive   = true
}

output "verified_access_instance_id" {
  description = "Verified Access instance whose client configuration file the laptops need."
  value       = aws_verifiedaccess_instance.this.id
}

output "export_client_config_command" {
  description = "Command that saves the Connectivity Client configuration file."
  value       = "aws ec2 export-verified-access-instance-client-configuration --verified-access-instance-id ${aws_verifiedaccess_instance.this.id} --region ${var.region}${var.aws_profile == null ? "" : " --profile ${var.aws_profile}"} > ClientConfig-${var.name}.json"
}

output "show_connection_command" {
  description = "Command that shows the endpoint status and the share's host name."
  value       = "GROUP_ID=${aws_verifiedaccess_group.files.id} REGION=${var.region} PROFILE=${var.aws_profile == null ? "" : var.aws_profile} ${abspath("${path.module}/../../../scripts/endpoint.sh")} show"
}

output "azure_vpn_tunnels" {
  description = "prod only: the two tunnel addresses and keys that the Azure administrator enters on the Azure VPN gateway."
  value = local.prod ? {
    tunnel1_address = aws_vpn_connection.azure[0].tunnel1_address
    tunnel1_key     = aws_vpn_connection.azure[0].tunnel1_preshared_key
    tunnel2_address = aws_vpn_connection.azure[0].tunnel2_address
    tunnel2_key     = aws_vpn_connection.azure[0].tunnel2_preshared_key
  } : null
  sensitive = true
}

output "alarm_topic_arn" {
  description = "prod only: the SNS topic that sends the alarm emails."
  value       = local.prod ? aws_sns_topic.alarms[0].arn : null
}
