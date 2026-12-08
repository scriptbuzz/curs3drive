# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.

output "gateway_id" {
  description = "Gateway ID. Windows uses it as the domain part of the guest user name."
  value       = module.file_share.gateway_id
}

output "smb_guest_password" {
  description = "Guest password for the share. Show it with: terraform output -raw smb_guest_password"
  value       = module.file_share.smb_guest_password
  sensitive   = true
}

output "verified_access_instance_id" {
  description = "Verified Access instance whose client configuration file the laptops need."
  value       = module.file_share.verified_access_instance_id
}

output "export_client_config_command" {
  description = "Command that saves the Connectivity Client configuration file."
  value       = module.file_share.export_client_config_command
}

output "show_connection_command" {
  description = "Command that shows the endpoint status and the share's host name."
  value       = module.file_share.show_connection_command
}
