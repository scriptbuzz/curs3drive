# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.

output "gateway_id" {
  description = "Gateway ID."
  value       = module.file_share.gateway_id
}

output "verified_access_instance_id" {
  description = "Verified Access instance whose client configuration file the laptops need."
  value       = module.file_share.verified_access_instance_id
}

output "export_client_config_command" {
  description = "Command that saves the Connectivity Client configuration file, which IT installs on each laptop."
  value       = module.file_share.export_client_config_command
}

output "show_connection_command" {
  description = "Command that shows the endpoint status and the share's host name."
  value       = module.file_share.show_connection_command
}

output "azure_vpn_tunnels" {
  description = "Tunnel addresses and keys for the Azure administrator. Show them with: terraform output -json azure_vpn_tunnels"
  value       = module.file_share.azure_vpn_tunnels
  sensitive   = true
}

output "alarm_topic_arn" {
  description = "SNS topic that sends the alarm emails."
  value       = module.file_share.alarm_topic_arn
}
