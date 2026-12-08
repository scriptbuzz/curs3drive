# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.
# ============================================================
# Production only
# ============================================================
# Every resource here has count = 0 in poc. In prod:
# - A customer managed KMS key encrypts the bucket, the file share and the gateway's disks.
# - VPC endpoints let the gateway reach S3 and Storage Gateway without internet access.
# - A Site-to-Site VPN to Azure lets the gateway reach the domain controllers of
#   Microsoft Entra Domain Services, and Route 53 Resolver sends the domain's name lookups there.
# - CloudWatch keeps the gateway, Verified Access and VPC flow logs, and alarms send email.

locals {
  prod_count = local.prod ? 1 : 0
  azure_cidr = try(var.azure_network.cidr, "")

  # Ports that a domain member uses to talk to its domain controllers.
  domain_ports = {
    dns-tcp      = { protocol = "tcp", from = 53, to = 53 }
    dns-udp      = { protocol = "udp", from = 53, to = 53 }
    kerberos-tcp = { protocol = "tcp", from = 88, to = 88 }
    kerberos-udp = { protocol = "udp", from = 88, to = 88 }
    time-udp     = { protocol = "udp", from = 123, to = 123 }
    rpc-tcp      = { protocol = "tcp", from = 135, to = 135 }
    ldap-tcp     = { protocol = "tcp", from = 389, to = 389 }
    ldap-udp     = { protocol = "udp", from = 389, to = 389 }
    smb-tcp      = { protocol = "tcp", from = 445, to = 445 }
    password-tcp = { protocol = "tcp", from = 464, to = 464 }
    password-udp = { protocol = "udp", from = 464, to = 464 }
    ldaps-tcp    = { protocol = "tcp", from = 636, to = 636 }
    catalog-tcp  = { protocol = "tcp", from = 3268, to = 3269 }
    rpc-high-tcp = { protocol = "tcp", from = 49152, to = 65535 }
  }

  # Ports that the gateway uses to reach the Storage Gateway VPC endpoint.
  storagegateway_ports = {
    https   = { from = 443, to = 443 }
    service = { from = 1026, to = 1028 }
    control = { from = 1031, to = 1031 }
    support = { from = 2222, to = 2222 }
  }
}

# ------------------------------------------------------------
# Customer managed KMS key
# ------------------------------------------------------------

resource "aws_kms_key" "this" {
  count = local.prod_count

  description             = "${var.name}: bucket, file share and gateway disks"
  enable_key_rotation     = true
  deletion_window_in_days = 30
}

resource "aws_kms_alias" "this" {
  count = local.prod_count

  name          = "alias/${var.name}"
  target_key_id = aws_kms_key.this[0].key_id
}

# ------------------------------------------------------------
# VPC endpoints, so the gateway needs no internet access
# ------------------------------------------------------------

resource "aws_vpc_endpoint" "s3" {
  count = local.prod_count

  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${var.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.private[0].id]
  tags              = { Name = "${var.name}-s3" }
}

resource "aws_security_group" "storagegateway_endpoint" {
  count = local.prod_count

  name        = "${var.name}-storagegateway-endpoint"
  description = "Storage Gateway VPC endpoint: only from the file gateway"
  vpc_id      = aws_vpc.this.id
}

resource "aws_vpc_security_group_ingress_rule" "storagegateway_endpoint" {
  for_each = local.prod ? local.storagegateway_ports : {}

  security_group_id            = aws_security_group.storagegateway_endpoint[0].id
  description                  = "Storage Gateway ${each.key} from the file gateway"
  referenced_security_group_id = aws_security_group.gateway.id
  ip_protocol                  = "tcp"
  from_port                    = each.value.from
  to_port                      = each.value.to
}

resource "aws_vpc_endpoint" "storagegateway" {
  count = local.prod_count

  vpc_id              = aws_vpc.this.id
  service_name        = "com.amazonaws.${var.region}.storagegateway"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.storagegateway_endpoint[0].id]
  private_dns_enabled = true
  tags                = { Name = "${var.name}-storagegateway" }
}

# ----- The gateway's outbound traffic, limited to what it needs -----

resource "aws_vpc_security_group_egress_rule" "gateway_to_storagegateway" {
  for_each = local.prod ? local.storagegateway_ports : {}

  security_group_id            = aws_security_group.gateway.id
  description                  = "Storage Gateway ${each.key} through the VPC endpoint"
  referenced_security_group_id = aws_security_group.storagegateway_endpoint[0].id
  ip_protocol                  = "tcp"
  from_port                    = each.value.from
  to_port                      = each.value.to
}

resource "aws_vpc_security_group_egress_rule" "gateway_to_s3" {
  count = local.prod_count

  security_group_id = aws_security_group.gateway.id
  description       = "HTTPS to S3 through the gateway VPC endpoint"
  prefix_list_id    = aws_vpc_endpoint.s3[0].prefix_list_id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "gateway_to_domain" {
  for_each = local.prod ? local.domain_ports : {}

  security_group_id = aws_security_group.gateway.id
  description       = "Domain controllers in Azure: ${each.key}"
  cidr_ipv4         = local.azure_cidr
  ip_protocol       = each.value.protocol
  from_port         = each.value.from
  to_port           = each.value.to
}

# ------------------------------------------------------------
# Site-to-Site VPN to the Azure network of Microsoft Entra Domain Services
# ------------------------------------------------------------
# An Azure administrator configures the Azure side with the tunnel addresses and keys
# that the azure_vpn_tunnels output shows.

resource "aws_vpn_gateway" "this" {
  count = local.prod_count

  vpc_id = aws_vpc.this.id
  tags   = { Name = var.name }
}

resource "aws_customer_gateway" "azure" {
  count = local.prod_count

  bgp_asn    = 65000
  ip_address = try(var.azure_network.vpn_gateway_ip, "")
  type       = "ipsec.1"
  tags       = { Name = "${var.name}-azure" }
}

resource "aws_vpn_connection" "azure" {
  count = local.prod_count

  vpn_gateway_id      = aws_vpn_gateway.this[0].id
  customer_gateway_id = aws_customer_gateway.azure[0].id
  type                = "ipsec.1"
  static_routes_only  = true
  tags                = { Name = "${var.name}-azure" }
}

resource "aws_vpn_connection_route" "azure" {
  count = local.prod_count

  destination_cidr_block = local.azure_cidr
  vpn_connection_id      = aws_vpn_connection.azure[0].id
}

resource "aws_vpn_gateway_route_propagation" "private" {
  count = local.prod_count

  vpn_gateway_id = aws_vpn_gateway.this[0].id
  route_table_id = aws_route_table.private[0].id
}

# ------------------------------------------------------------
# Name lookups for the domain go to the domain controllers
# ------------------------------------------------------------

resource "aws_security_group" "resolver" {
  count = local.prod_count

  name        = "${var.name}-resolver"
  description = "Route 53 Resolver: DNS to the domain controllers only"
  vpc_id      = aws_vpc.this.id
}

resource "aws_vpc_security_group_egress_rule" "resolver" {
  for_each = local.prod ? toset(["tcp", "udp"]) : toset([])

  security_group_id = aws_security_group.resolver[0].id
  description       = "DNS to the domain controllers over ${each.key}"
  cidr_ipv4         = local.azure_cidr
  ip_protocol       = each.key
  from_port         = 53
  to_port           = 53
}

resource "aws_route53_resolver_endpoint" "outbound" {
  count = local.prod_count

  name               = "${var.name}-outbound"
  direction          = "OUTBOUND"
  security_group_ids = [aws_security_group.resolver[0].id]

  ip_address {
    subnet_id = aws_subnet.private[0].id
  }

  ip_address {
    subnet_id = aws_subnet.private[1].id
  }
}

resource "aws_route53_resolver_rule" "domain" {
  count = local.prod_count

  name                 = "${var.name}-domain"
  domain_name          = try(var.active_directory.domain_name, "")
  rule_type            = "FORWARD"
  resolver_endpoint_id = aws_route53_resolver_endpoint.outbound[0].id

  dynamic "target_ip" {
    for_each = try(var.active_directory.domain_controllers, [])
    content {
      ip = target_ip.value
    }
  }
}

resource "aws_route53_resolver_rule_association" "domain" {
  count = local.prod_count

  resolver_rule_id = aws_route53_resolver_rule.domain[0].id
  vpc_id           = aws_vpc.this.id
}

# ------------------------------------------------------------
# Logs
# ------------------------------------------------------------

resource "aws_cloudwatch_log_group" "gateway" {
  count = local.prod_count

  name              = "/${var.name}/gateway"
  retention_in_days = var.log_retention_days
}

resource "aws_cloudwatch_log_group" "verified_access" {
  count = local.prod_count

  name              = "/${var.name}/verified-access"
  retention_in_days = var.log_retention_days
}

resource "aws_cloudwatch_log_group" "flow_logs" {
  count = local.prod_count

  name              = "/${var.name}/vpc-flow-logs"
  retention_in_days = var.log_retention_days
}

data "aws_iam_policy_document" "flow_logs_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_iam_role" "flow_logs" {
  count = local.prod_count

  name               = "${var.name}-flow-logs"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume.json
}

data "aws_iam_policy_document" "flow_logs" {
  statement {
    actions = [
      "logs:CreateLogStream",
      "logs:DescribeLogStreams",
      "logs:PutLogEvents",
    ]
    resources = ["arn:${data.aws_partition.current.partition}:logs:${var.region}:${data.aws_caller_identity.current.account_id}:log-group:/${var.name}/vpc-flow-logs:*"]
  }
}

resource "aws_iam_role_policy" "flow_logs" {
  count = local.prod_count

  name   = "flow-logs"
  role   = aws_iam_role.flow_logs[0].id
  policy = data.aws_iam_policy_document.flow_logs.json
}

resource "aws_flow_log" "this" {
  count = local.prod_count

  vpc_id          = aws_vpc.this.id
  traffic_type    = "ALL"
  log_destination = aws_cloudwatch_log_group.flow_logs[0].arn
  iam_role_arn    = aws_iam_role.flow_logs[0].arn
}

# ------------------------------------------------------------
# Alarms, sent by email
# ------------------------------------------------------------

resource "aws_sns_topic" "alarms" {
  count = local.prod_count

  name              = "${var.name}-alarms"
  kms_master_key_id = "alias/aws/sns"
}

resource "aws_sns_topic_subscription" "alarms" {
  count = local.prod && var.alarm_email != "" ? 1 : 0

  topic_arn = aws_sns_topic.alarms[0].arn
  protocol  = "email"
  endpoint  = var.alarm_email
}

locals {
  alarms = {
    health = {
      metric      = "HealthNotifications"
      statistic   = "Sum"
      comparison  = "GreaterThanOrEqualToThreshold"
      threshold   = 1
      periods     = 1
      description = "The gateway reported a health problem."
    }
    availability = {
      metric      = "AvailabilityNotifications"
      statistic   = "Sum"
      comparison  = "GreaterThanOrEqualToThreshold"
      threshold   = 1
      periods     = 1
      description = "The gateway reported that it was unavailable."
    }
    upload-backlog = {
      metric      = "CachePercentDirty"
      statistic   = "Average"
      comparison  = "GreaterThanThreshold"
      threshold   = 80
      periods     = 3
      description = "More than 80 percent of the cache holds changes that are not yet uploaded to S3."
    }
    cache-hits = {
      metric      = "CacheHitPercent"
      statistic   = "Average"
      comparison  = "LessThanThreshold"
      threshold   = 50
      periods     = 12
      description = "Fewer than half of the reads came from the cache for an hour, so the cache may be too small."
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "gateway" {
  for_each = local.prod ? local.alarms : {}

  alarm_name          = "${var.name}-${each.key}"
  alarm_description   = each.value.description
  namespace           = "AWS/StorageGateway"
  metric_name         = each.value.metric
  statistic           = each.value.statistic
  comparison_operator = each.value.comparison
  threshold           = each.value.threshold
  period              = 300
  evaluation_periods  = each.value.periods
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alarms[0].arn]
  ok_actions          = [aws_sns_topic.alarms[0].arn]

  dimensions = {
    GatewayId   = aws_storagegateway_gateway.this.gateway_id
    GatewayName = var.name
  }
}
