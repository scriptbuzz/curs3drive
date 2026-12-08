# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.
# Plan-only checks of the production environment, with simulated AWS responses.
# They create nothing in AWS.

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = { names = ["us-east-1a", "us-east-1b"] }
  }
  mock_data "aws_ssm_parameter" {
    defaults = { value = "ami-0123456789abcdef0" }
  }
  mock_data "aws_caller_identity" {
    defaults = { account_id = "444455556666" }
  }
  mock_data "aws_partition" {
    defaults = { partition = "aws" }
  }
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}" }
  }
  mock_resource "aws_kms_key" {
    defaults = { arn = "arn:aws:kms:us-east-1:444455556666:key/00000000-0000-0000-0000-000000000000" }
  }
  mock_resource "aws_vpc_endpoint" {
    defaults = { dns_entry = [{ dns_name = "vpce-0123.storagegateway.us-east-1.vpce.amazonaws.com", hosted_zone_id = "Z0000000000000" }] }
  }
}

mock_provider "random" {}

variables {
  environment          = "prod"
  name                 = "cur-files"
  region               = "us-east-1"
  vpc_cidr             = "10.70.0.0/16"
  bucket_name          = "example-cur-files-prod"
  instance_type        = "m5.2xlarge"
  cache_size_gib       = 1024
  trust_provider       = "oidc"
  allowed_email_domain = "example.com"
  entra_tenant_id      = "00000000-0000-0000-0000-000000000000"
  entra_client_id      = "11111111-1111-1111-1111-111111111111"
  entra_client_secret  = "example-secret"

  active_directory = {
    domain_name        = "aadds.example.com"
    domain_controllers = ["10.80.0.4", "10.80.0.5"]
    username           = "svc-cur-gateway"
    user_groups        = ["Billers"]
    admin_groups       = ["Billing Admins"]
  }
  active_directory_password = "example-password"

  azure_network = {
    vpn_gateway_ip = "198.51.100.20"
    cidr           = "10.80.0.0/16"
  }

  alarm_email = "billing-ops@example.com"
}

run "no_internet_access" {
  command = plan

  assert {
    condition     = length(aws_internet_gateway.this) == 0 && length(aws_eip.gateway) == 0 && length(aws_subnet.public) == 0
    error_message = "Production should have no internet gateway, public subnet or public address."
  }
  assert {
    condition     = length(aws_vpc_security_group_egress_rule.gateway_all) == 0
    error_message = "Production should not let the gateway send traffic anywhere."
  }
  assert {
    condition     = length(aws_vpc_endpoint.s3) == 1 && length(aws_vpc_endpoint.storagegateway) == 1
    error_message = "Production should reach S3 and Storage Gateway through VPC endpoints."
  }
  assert {
    condition     = terraform_data.smb_endpoint.input.port == "445"
    error_message = "Verified Access should forward only port 445."
  }
}

run "each_person_signs_in" {
  command = plan

  assert {
    condition     = aws_storagegateway_smb_file_share.files.authentication == "ActiveDirectory"
    error_message = "Production should sign people in with their own accounts."
  }
  assert {
    condition     = tolist(aws_storagegateway_smb_file_share.files.valid_user_list) == tolist(["@Billers"])
    error_message = "Only the Billers group should be able to use the share."
  }
  assert {
    condition     = aws_storagegateway_smb_file_share.files.smb_acl_enabled
    error_message = "Folder permissions should come from Windows access control lists."
  }
  assert {
    condition     = strcontains(aws_verifiedaccess_group.files.policy_document, "context.cur.email like \"*@example.com\"")
    error_message = "The connection policy should allow the Billers' email domain."
  }
  assert {
    condition     = aws_verifiedaccess_trust_provider.users.user_trust_provider_type == "oidc"
    error_message = "Production should sign in with Entra ID directly."
  }
}

run "encrypted_with_own_key" {
  command = plan

  assert {
    condition     = aws_storagegateway_smb_file_share.files.kms_encrypted
    error_message = "The share should use the customer managed key."
  }
  assert {
    condition     = length(aws_kms_key.this) == 1 && aws_kms_key.this[0].enable_key_rotation && aws_ebs_volume.cache.encrypted
    error_message = "Production should have its own rotating key, and an encrypted cache disk."
  }
  assert {
    condition     = !aws_s3_bucket.files.force_destroy
    error_message = "The production bucket must not be deletable together with its files."
  }
}

run "logs_and_alarms" {
  command = plan

  assert {
    condition     = length(aws_verifiedaccess_instance_logging_configuration.this) == 1 && length(aws_flow_log.this) == 1
    error_message = "Production should log connections and network traffic."
  }
  assert {
    condition     = length(aws_cloudwatch_metric_alarm.gateway) == 4 && length(aws_sns_topic_subscription.alarms) == 1
    error_message = "Production should have four gateway alarms that send email."
  }
}

run "prod_needs_domain" {
  command = plan

  variables {
    active_directory_password = ""
  }

  expect_failures = [aws_storagegateway_gateway.this]
}
