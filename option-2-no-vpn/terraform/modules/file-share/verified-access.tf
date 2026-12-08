# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.
# ============================================================
# AWS Verified Access in place of the VPN
# ============================================================
# Each user signs in, Verified Access checks the policy below, and only then
# forwards TCP port 445 to the gateway's private address. Laptops need AWS's
# Connectivity Client and the client configuration file that this instance exports.

locals {
  oidc = var.trust_provider == "oidc"

  # The policy checks the signed-in person's email address. The claim path differs by sign-in service.
  email_claim = local.oidc ? "context.cur.email" : "context.cur.user.email.address"

  # A list of addresses suits a small test group. A domain suits production, where the Entra
  # app registration decides who may sign in at all, through the Entra group assigned to it.
  email_condition = length(var.allowed_emails) > 0 ? "${jsonencode(var.allowed_emails)}.contains(${local.email_claim})" : "${local.email_claim} like \"*@${var.allowed_email_domain}\""

  access_policy = <<-CEDAR
    permit(principal, action, resource)
    when {
      ${local.email_condition}
    };
  CEDAR

  entra = "https://login.microsoftonline.com/${var.entra_tenant_id}"
}

resource "aws_verifiedaccess_instance" "this" {
  description  = "${var.name} instance"
  fips_enabled = var.fips_enabled
  tags         = { Name = var.name }
}

resource "aws_verifiedaccess_trust_provider" "users" {
  description              = "${var.name} user sign-in"
  policy_reference_name    = "cur"
  trust_provider_type      = "user"
  user_trust_provider_type = var.trust_provider

  # Entra ID values for the Connectivity Client. Used only when trust_provider is oidc.
  dynamic "native_application_oidc_options" {
    for_each = local.oidc ? [1] : []
    content {
      issuer                      = "${local.entra}/v2.0"
      authorization_endpoint      = "${local.entra}/oauth2/v2.0/authorize"
      token_endpoint              = "${local.entra}/oauth2/v2.0/token"
      user_info_endpoint          = "https://graph.microsoft.com/oidc/userinfo"
      public_signing_key_endpoint = "${local.entra}/discovery/v2.0/keys"
      client_id                   = var.entra_client_id
      client_secret               = var.entra_client_secret
      scope                       = "openid profile email offline_access"
    }
  }

  tags = { Name = var.name }

  lifecycle {
    precondition {
      condition     = !local.oidc || (var.entra_tenant_id != "" && var.entra_client_id != "" && var.entra_client_secret != "")
      error_message = "trust_provider oidc needs entra_tenant_id, entra_client_id and entra_client_secret."
    }
  }
}

resource "aws_verifiedaccess_instance_trust_provider_attachment" "users" {
  verifiedaccess_instance_id       = aws_verifiedaccess_instance.this.id
  verifiedaccess_trust_provider_id = aws_verifiedaccess_trust_provider.users.id
}

resource "aws_verifiedaccess_group" "files" {
  verifiedaccess_instance_id = aws_verifiedaccess_instance.this.id
  description                = "${var.name} file share"
  policy_document            = local.access_policy
  tags                       = { Name = var.name }

  depends_on = [aws_verifiedaccess_instance_trust_provider_attachment.users]

  lifecycle {
    precondition {
      condition     = length(var.allowed_emails) > 0 || can(regex("^[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$", var.allowed_email_domain))
      error_message = "Set allowed_emails, or set allowed_email_domain to a domain such as example.com."
    }
  }
}

# prod: every connection attempt is logged, with the identity details that the policy checked.
resource "aws_verifiedaccess_instance_logging_configuration" "this" {
  count = local.prod_count

  verifiedaccess_instance_id = aws_verifiedaccess_instance.this.id

  access_logs {
    include_trust_context = true

    cloudwatch_logs {
      enabled   = true
      log_group = aws_cloudwatch_log_group.verified_access[0].name
    }
  }
}

# The endpoint's own security group may send only SMB, and only to the gateway.
resource "aws_security_group" "endpoint" {
  name        = "${var.name}-endpoint"
  description = "Verified Access endpoint: SMB to the gateway only"
  vpc_id      = aws_vpc.this.id
}

resource "aws_vpc_security_group_egress_rule" "endpoint_to_gateway" {
  security_group_id            = aws_security_group.endpoint.id
  description                  = "SMB to the file gateway"
  referenced_security_group_id = aws_security_group.gateway.id
  ip_protocol                  = "tcp"
  from_port                    = 445
  to_port                      = 445
}

resource "aws_vpc_security_group_ingress_rule" "smb_from_endpoint" {
  security_group_id            = aws_security_group.gateway.id
  description                  = "SMB from Verified Access only"
  referenced_security_group_id = aws_security_group.endpoint.id
  ip_protocol                  = "tcp"
  from_port                    = 445
  to_port                      = 445
}

# The endpoint forwards only TCP port 445 to the gateway's private address.
# Terraform creates and deletes it through the AWS CLI, because provider 6.73.0 sends an
# empty port next to the port range, which AWS rejects for TCP endpoints.
resource "terraform_data" "smb_endpoint" {
  input = {
    script   = abspath("${path.module}/../../../scripts/endpoint.sh")
    group_id = aws_verifiedaccess_group.files.id
    eni_id   = aws_instance.gateway.primary_network_interface_id
    sg_id    = aws_security_group.endpoint.id
    name     = var.name
    env      = var.environment
    port     = "445"
    region   = var.region
    profile  = var.aws_profile == null ? "" : var.aws_profile
  }

  provisioner "local-exec" {
    command = "${self.input.script} create"
    environment = {
      GROUP_ID    = self.input.group_id
      ENI_ID      = self.input.eni_id
      SG_ID       = self.input.sg_id
      NAME        = self.input.name
      ENVIRONMENT = self.input.env
      PORT        = self.input.port
      REGION      = self.input.region
      PROFILE     = self.input.profile
    }
  }

  provisioner "local-exec" {
    when    = destroy
    command = "${self.input.script} delete"
    environment = {
      GROUP_ID = self.input.group_id
      REGION   = self.input.region
      PROFILE  = self.input.profile
    }
  }

  depends_on = [
    aws_vpc_security_group_egress_rule.endpoint_to_gateway,
    aws_vpc_security_group_ingress_rule.smb_from_endpoint,
  ]
}
