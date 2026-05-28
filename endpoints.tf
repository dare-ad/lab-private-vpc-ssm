# ---------------------------------------------------------------------
# Locals for endpoint service names
# ---------------------------------------------------------------------
# Building service names from the region variable keeps this lab
# portable to other regions (and to GovCloud, where service names
# follow the pattern com.amazonaws.us-gov-west-1.<service>).
# ---------------------------------------------------------------------
locals {
  ssm_endpoint_services = {
    ssm         = "com.amazonaws.${var.aws_region}.ssm"
    ssmmessages = "com.amazonaws.${var.aws_region}.ssmmessages"
    ec2messages = "com.amazonaws.${var.aws_region}.ec2messages"
    logs        = "com.amazonaws.${var.aws_region}.logs"
  }
}

# ---------------------------------------------------------------------
# Interface endpoints (SSM trio)
# ---------------------------------------------------------------------
# private_dns_enabled = true is the MAGIC that makes this work without
# any agent reconfiguration. With it on, AWS injects DNS records into
# the VPC's resolver so that the normal service hostname (e.g.
# ssm.us-east-1.amazonaws.com) resolves to the endpoint's private IPs
# instead of the public ones. The SSM agent doesn't know or care that
# it's talking to a VPC endpoint — it just makes a normal HTTPS call.
#
# This is why enable_dns_support + enable_dns_hostnames had to be true
# on the VPC in Phase 2. Without those, private_dns_enabled is a no-op.
# ---------------------------------------------------------------------
resource "aws_vpc_endpoint" "ssm_interface" {
  for_each = local.ssm_endpoint_services

  vpc_id              = aws_vpc.lab.id
  service_name        = each.value
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [aws_subnet.private.id]
  security_group_ids  = [aws_security_group.endpoints.id]
  private_dns_enabled = true

  tags = {
    Name = "${var.name_prefix}-${each.key}-endpoint"
  }
}

# ---------------------------------------------------------------------
# Gateway endpoint (S3)
# ---------------------------------------------------------------------
# Gateway endpoints are a different beast: no ENI, no SG, free.
# They work by inserting a prefix-list route into the route table,
# so that traffic to S3's public IP ranges gets redirected to the
# AWS-internal path before it leaves the VPC.
#
# This is why we attach route_table_ids here — Terraform writes the
# route entry for us. If you forget this, the endpoint exists but
# does nothing.
# ---------------------------------------------------------------------
resource "aws_vpc_endpoint" "s3_gateway" {
  vpc_id            = aws_vpc.lab.id
  service_name      = "com.amazonaws.${var.aws_region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.private.id]

  tags = {
    Name = "${var.name_prefix}-s3-endpoint"
  }
}
