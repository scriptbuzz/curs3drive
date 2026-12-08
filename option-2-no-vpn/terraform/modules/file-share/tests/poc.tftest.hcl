# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.
# Plan-only checks of the proof-of-concept environment, with simulated AWS responses.
# They create nothing in AWS.

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = { names = ["us-east-1a", "us-east-1b"] }
  }
  mock_data "aws_ssm_parameter" {
    defaults = { value = "ami-0123456789abcdef0" }
  }
  mock_data "aws_caller_identity" {
    defaults = { account_id = "111122223333" }
  }
  mock_data "aws_partition" {
    defaults = { partition = "aws" }
  }
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}" }
  }
}

mock_provider "random" {}

variables {
  environment    = "poc"
  name           = "cur-no-vpn"
  region         = "us-east-1"
  vpc_cidr       = "10.60.0.0/16"
  bucket_name    = "example-cur-no-vpn"
  instance_type  = "m5.xlarge"
  cache_size_gib = 150
  trust_provider = "iam-identity-center"
  allowed_emails = ["first.last@example.com", "second.person@example.com"]
}

run "identity_center_sign_in" {
  command = plan

  assert {
    condition     = aws_verifiedaccess_trust_provider.users.user_trust_provider_type == "iam-identity-center"
    error_message = "The proof of concept should sign in through IAM Identity Center."
  }
  assert {
    condition     = strcontains(aws_verifiedaccess_group.files.policy_document, "[\"first.last@example.com\",\"second.person@example.com\"].contains(context.cur.user.email.address)")
    error_message = "The policy should allow only the listed addresses."
  }
  assert {
    condition     = length(aws_verifiedaccess_trust_provider.users.native_application_oidc_options) == 0
    error_message = "Entra settings should be absent for IAM Identity Center."
  }
}

run "entra_sign_in" {
  command = plan

  variables {
    trust_provider      = "oidc"
    entra_tenant_id     = "00000000-0000-0000-0000-000000000000"
    entra_client_id     = "11111111-1111-1111-1111-111111111111"
    entra_client_secret = "example-secret"
  }

  assert {
    condition     = strcontains(aws_verifiedaccess_group.files.policy_document, ".contains(context.cur.email)")
    error_message = "The policy should read the email claim from Entra."
  }
  assert {
    condition     = aws_verifiedaccess_trust_provider.users.native_application_oidc_options[0].issuer == "https://login.microsoftonline.com/00000000-0000-0000-0000-000000000000/v2.0"
    error_message = "The issuer should be the Entra tenant."
  }
}

run "entra_needs_values" {
  command = plan

  variables {
    trust_provider = "oidc"
  }

  expect_failures = [aws_verifiedaccess_trust_provider.users]
}

run "someone_must_be_allowed" {
  command = plan

  variables {
    allowed_emails = []
  }

  expect_failures = [aws_verifiedaccess_group.files]
}

run "poc_shape" {
  command = plan

  variables {
    activation_cidrs = []
  }

  assert {
    condition     = terraform_data.smb_endpoint.input.port == "445"
    error_message = "Verified Access should forward only port 445."
  }
  assert {
    condition     = length(aws_vpc_security_group_ingress_rule.activation) == 0
    error_message = "Without activation addresses, the gateway should have no rule open to the internet."
  }
  assert {
    condition     = aws_s3_bucket.files.force_destroy
    error_message = "The test bucket must be deletable with its files."
  }
  assert {
    condition     = aws_storagegateway_smb_file_share.files.authentication == "GuestAccess"
    error_message = "The proof of concept uses the shared guest sign-in."
  }
  assert {
    condition     = length(aws_eip.gateway) == 1 && length(aws_subnet.private) == 0 && length(aws_kms_key.this) == 0
    error_message = "The proof of concept should have a public address and none of the production parts."
  }
}
