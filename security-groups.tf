# ---------------------------------------------------------------------
# Security group: private EC2 instance
# ---------------------------------------------------------------------
# Inbound: NOTHING. Not even SSH. Session Manager doesn't need
# inbound — the SSM agent makes an outbound connection to the
# SSM service and AWS holds it open. This is the entire reason
# we don't need port 22 open.
#
# Outbound: 443 to the endpoint SG only. The SSM agent only ever
# talks HTTPS to AWS service endpoints.
# ---------------------------------------------------------------------
resource "aws_security_group" "instance" {
  name        = "${var.name_prefix}-instance-sg"
  description = "Private EC2 instance SG. Zero inbound. Egress 443 to endpoints only."
  vpc_id      = aws_vpc.lab.id

  tags = {
    Name = "${var.name_prefix}-instance-sg"
  }
}

resource "aws_vpc_security_group_egress_rule" "instance_to_endpoints_443" {
  security_group_id            = aws_security_group.instance.id
  referenced_security_group_id = aws_security_group.endpoints.id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
  description                  = "HTTPS to VPC interface endpoints"
}

# ---------------------------------------------------------------------
# Security group: VPC interface endpoints
# ---------------------------------------------------------------------
# Inbound: 443 from the instance SG only. No other source can hit
# these endpoints — even if something else somehow ended up in the
# VPC, it couldn't reach the SSM control plane.
#
# Outbound: none. AWS-managed endpoints don't initiate connections
# back into your VPC. (Default AWS SG behavior allows all egress;
# we explicitly do NOT recreate that with a rule resource, leaving
# the SG egress-empty.)
# ---------------------------------------------------------------------
resource "aws_security_group" "endpoints" {
  name        = "${var.name_prefix}-endpoints-sg"
  description = "VPC interface endpoint SG. Ingress 443 from instance SG only."
  vpc_id      = aws_vpc.lab.id

  tags = {
    Name = "${var.name_prefix}-endpoints-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "endpoints_from_instance_443" {
  security_group_id            = aws_security_group.endpoints.id
  referenced_security_group_id = aws_security_group.instance.id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
  description                  = "HTTPS from private instance"
}
