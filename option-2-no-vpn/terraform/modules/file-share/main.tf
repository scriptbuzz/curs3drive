# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.
# The file gateway, its network, the bucket and the gateway's IAM role, for both environments.
# Port 445 is never open to the internet. Only Verified Access reaches it.
# poc: a public subnet, an Elastic IP address and one shared guest password.
# prod: private subnets with no internet access, VPC endpoints, a KMS key, and sign-in with each
# person's own account through Microsoft Entra Domain Services. See production.tf.

data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_ssm_parameter" "gateway_ami" {
  name = "/aws/service/storagegateway/ami/FILE_S3/latest"
}

locals {
  prod       = var.environment == "prod"
  poc        = !local.prod
  azs        = slice(data.aws_availability_zones.available.names, 0, 2)
  bucket_arn = "arn:${data.aws_partition.current.partition}:s3:::${var.bucket_name}"

  gateway_subnet_id = local.prod ? aws_subnet.private[0].id : aws_subnet.public[0].id
  kms_key_arn       = local.prod ? aws_kms_key.this[0].arn : null
}

# The shared guest password exists only in poc. In prod, each person signs in with their own account.
resource "random_password" "smb_guest" {
  count = local.poc ? 1 : 0

  length  = 24
  special = false
}

# ============================================================
# Network: this option's own VPC
# ============================================================

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = var.name }
}

# ----- poc: one public subnet with internet access -----

resource "aws_internet_gateway" "this" {
  count = local.poc ? 1 : 0

  vpc_id = aws_vpc.this.id
  tags   = { Name = var.name }
}

resource "aws_subnet" "public" {
  count = local.poc ? 1 : 0

  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, 0)
  availability_zone = local.azs[0]
  tags              = { Name = "${var.name}-public" }
}

resource "aws_route_table" "public" {
  count = local.poc ? 1 : 0

  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this[0].id
  }

  tags = { Name = "${var.name}-public" }
}

resource "aws_route_table_association" "public" {
  count = local.poc ? 1 : 0

  subnet_id      = aws_subnet.public[0].id
  route_table_id = aws_route_table.public[0].id
}

# ----- prod: two private subnets with no route to the internet -----
# The gateway reaches AWS through VPC endpoints, and the domain controllers through the
# Site-to-Site VPN to Azure. Both are in production.tf.

resource "aws_subnet" "private" {
  count = local.prod ? 2 : 0

  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, 10 + count.index)
  availability_zone = local.azs[count.index]
  tags              = { Name = "${var.name}-private-${count.index + 1}" }
}

resource "aws_route_table" "private" {
  count = local.prod ? 1 : 0

  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.name}-private" }
}

resource "aws_route_table_association" "private" {
  count = local.prod ? 2 : 0

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private[0].id
}

# ----- The gateway's security group, in both environments -----

resource "aws_security_group" "gateway" {
  name        = "${var.name}-gateway"
  description = "File gateway: SMB only from Verified Access"
  vpc_id      = aws_vpc.this.id
}

# HTTP from the computer that runs Terraform, needed once to activate the gateway.
resource "aws_vpc_security_group_ingress_rule" "activation" {
  for_each = toset(var.activation_cidrs)

  security_group_id = aws_security_group.gateway.id
  description       = "One-time gateway activation from the Terraform computer"
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

# poc: the gateway may send anything. prod limits its outbound traffic in production.tf.
resource "aws_vpc_security_group_egress_rule" "gateway_all" {
  count = local.poc ? 1 : 0

  security_group_id = aws_security_group.gateway.id
  description       = "Outbound access to AWS services"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# ============================================================
# Bucket for the workbooks
# ============================================================

resource "aws_s3_bucket" "files" {
  bucket = var.bucket_name

  # poc: terraform destroy deletes the bucket with all its files and old versions.
  # prod: the bucket must be emptied by hand before it can be deleted.
  force_destroy = local.poc
}

resource "aws_s3_bucket_ownership_controls" "files" {
  bucket = aws_s3_bucket.files.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "files" {
  bucket                  = aws_s3_bucket.files.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# poc uses S3's own keys. prod uses the customer managed KMS key from production.tf.
resource "aws_s3_bucket_server_side_encryption_configuration" "files" {
  bucket = aws_s3_bucket.files.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = local.prod ? "aws:kms" : "AES256"
      kms_master_key_id = local.kms_key_arn
    }
    bucket_key_enabled = local.prod
  }
}

resource "aws_s3_bucket_versioning" "files" {
  bucket = aws_s3_bucket.files.id

  versioning_configuration {
    status = "Enabled"
  }
}

# ============================================================
# IAM role the gateway uses to read and write the bucket
# ============================================================

data "aws_iam_policy_document" "gateway_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["storagegateway.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_iam_role" "gateway_s3" {
  name               = "${var.name}-s3-access"
  assume_role_policy = data.aws_iam_policy_document.gateway_assume.json
}

data "aws_iam_policy_document" "gateway_s3" {
  statement {
    sid = "Bucket"
    actions = [
      "s3:GetAccelerateConfiguration",
      "s3:GetBucketLocation",
      "s3:GetBucketVersioning",
      "s3:ListBucket",
      "s3:ListBucketVersions",
      "s3:ListBucketMultipartUploads",
    ]
    resources = [local.bucket_arn]
  }

  statement {
    sid = "Objects"
    actions = [
      "s3:AbortMultipartUpload",
      "s3:DeleteObject",
      "s3:DeleteObjectVersion",
      "s3:GetObject",
      "s3:GetObjectAcl",
      "s3:GetObjectVersion",
      "s3:ListMultipartUploadParts",
      "s3:PutObject",
      "s3:PutObjectAcl",
    ]
    resources = ["${local.bucket_arn}/*"]
  }

  # prod: the bucket is encrypted with the customer managed key, so the gateway must be able to use it.
  dynamic "statement" {
    for_each = local.prod ? [1] : []
    content {
      sid       = "Key"
      actions   = ["kms:Decrypt", "kms:Encrypt", "kms:GenerateDataKey"]
      resources = [local.kms_key_arn]
    }
  }
}

resource "aws_iam_role_policy" "gateway_s3" {
  name   = "s3-access"
  role   = aws_iam_role.gateway_s3.id
  policy = data.aws_iam_policy_document.gateway_s3.json
}

# ============================================================
# Gateway machine on EC2
# ============================================================

resource "aws_instance" "gateway" {
  ami                    = nonsensitive(data.aws_ssm_parameter.gateway_ami.value)
  instance_type          = var.instance_type
  subnet_id              = local.gateway_subnet_id
  vpc_security_group_ids = [aws_security_group.gateway.id]

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = var.require_imdsv2 ? "required" : "optional"
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 80
    encrypted   = true
    kms_key_id  = local.kms_key_arn
  }

  tags = { Name = var.name }

  lifecycle {
    ignore_changes = [ami]
  }
}

resource "aws_ebs_volume" "cache" {
  availability_zone = local.azs[0]
  type              = "gp3"
  size              = var.cache_size_gib
  encrypted         = true
  kms_key_id        = local.kms_key_arn

  tags = { Name = "${var.name}-cache" }
}

resource "aws_volume_attachment" "cache" {
  device_name = "/dev/sdf"
  volume_id   = aws_ebs_volume.cache.id
  instance_id = aws_instance.gateway.id
}

# poc only: a public address for activation and for the gateway's own traffic to AWS.
# Port 445 stays closed on it.
resource "aws_eip" "gateway" {
  count = local.poc ? 1 : 0

  domain   = "vpc"
  instance = aws_instance.gateway.id
  tags     = { Name = var.name }

  depends_on = [aws_internet_gateway.this]
}

resource "aws_storagegateway_gateway" "this" {
  gateway_name     = var.name
  gateway_type     = "FILE_S3"
  gateway_timezone = var.gateway_timezone

  # Terraform activates the gateway over TCP port 80, unless an activation key was given.
  # poc uses the public address. prod uses the private address and the Storage Gateway VPC endpoint.
  activation_key       = var.activation_key == "" ? null : var.activation_key
  gateway_ip_address   = var.activation_key != "" ? null : (local.prod ? aws_instance.gateway.private_ip : aws_eip.gateway[0].public_ip)
  gateway_vpc_endpoint = local.prod ? aws_vpc_endpoint.storagegateway[0].dns_entry[0].dns_name : null

  smb_guest_password    = local.poc ? random_password.smb_guest[0].result : null
  smb_security_strategy = "MandatoryEncryption"

  # prod: the gateway joins the Microsoft Entra Domain Services domain.
  dynamic "smb_active_directory_settings" {
    for_each = local.prod ? [var.active_directory] : []
    content {
      domain_name         = smb_active_directory_settings.value.domain_name
      domain_controllers  = smb_active_directory_settings.value.domain_controllers
      username            = smb_active_directory_settings.value.username
      password            = var.active_directory_password
      organizational_unit = smb_active_directory_settings.value.organizational_unit
      timeout_in_seconds  = 60
    }
  }

  cloudwatch_log_group_arn = local.prod ? aws_cloudwatch_log_group.gateway[0].arn : null

  depends_on = [
    aws_volume_attachment.cache,
    aws_route_table_association.public,
    aws_route_table_association.private,
    aws_vpc_security_group_ingress_rule.activation,
    aws_vpn_connection_route.azure,
    aws_route53_resolver_rule_association.domain,
  ]

  lifecycle {
    precondition {
      condition     = local.poc || (var.active_directory != null && var.active_directory_password != "" && var.azure_network != null)
      error_message = "prod needs active_directory, active_directory_password and azure_network."
    }
  }
}

data "aws_storagegateway_local_disk" "cache" {
  gateway_arn = aws_storagegateway_gateway.this.arn
  disk_path   = var.cache_disk_path
}

resource "aws_storagegateway_cache" "this" {
  gateway_arn = aws_storagegateway_gateway.this.arn
  disk_id     = data.aws_storagegateway_local_disk.cache.disk_id
}

# poc: one shared guest sign-in.
# prod: each person signs in with their own Entra account, and only the listed groups may use the share.
resource "aws_storagegateway_smb_file_share" "files" {
  gateway_arn     = aws_storagegateway_gateway.this.arn
  location_arn    = local.bucket_arn
  role_arn        = aws_iam_role.gateway_s3.arn
  file_share_name = "cur"
  oplocks_enabled = true

  authentication           = local.prod ? "ActiveDirectory" : "GuestAccess"
  valid_user_list          = local.prod ? [for g in var.active_directory.user_groups : "@${g}"] : null
  admin_user_list          = local.prod ? [for g in var.active_directory.admin_groups : "@${g}"] : null
  smb_acl_enabled          = local.prod
  access_based_enumeration = local.prod

  kms_encrypted = local.prod
  kms_key_arn   = local.kms_key_arn

  cache_attributes {
    cache_stale_timeout_in_seconds = 300
  }

  depends_on = [
    aws_storagegateway_cache.this,
    aws_iam_role_policy.gateway_s3,
    aws_s3_bucket_public_access_block.files,
  ]
}
