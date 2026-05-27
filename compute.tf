# ---------------------------------------------------------------------
# Latest Amazon Linux 2023 AMI
# ---------------------------------------------------------------------
# Looking up the AMI ID at plan time means we always get the latest
# patched image without hardcoding an ID that goes stale. AL2023
# ships with SSM Agent pre-installed and enabled, so no user_data
# script is needed to get it running.
#
# owners = ["amazon"] is the trust boundary — only AWS-published
# AMIs match. Without it, a malicious AMI publisher could in theory
# register an AMI matching the name pattern.
# ---------------------------------------------------------------------
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

# ---------------------------------------------------------------------
# The private EC2 instance
# ---------------------------------------------------------------------
# This is the entire instance, intentionally minimal:
#  - t3.micro: free-tier-friendly, plenty for an SSM-only host
#  - No key_name: no SSH key pair. There is no SSH path in or out.
#  - No associate_public_ip_address: even if the subnet allowed it
#    (which it doesn't), we'd refuse it.
#  - Encrypted root volume: cheap, default-on hygiene that lights up
#    every "EBS volume not encrypted" Config rule as compliant.
# ---------------------------------------------------------------------
resource "aws_instance" "private" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.private.id
  vpc_security_group_ids = [aws_security_group.instance.id]
  iam_instance_profile   = aws_iam_instance_profile.ssm_instance_profile.name

  metadata_options {
    http_tokens                 = "required" # IMDSv2 only — IMDSv1 disabled
    http_endpoint               = "enabled"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 8
    encrypted   = true
  }

  tags = {
    Name = "${var.name_prefix}-private-host"
  }

  # The instance MUST be created after the SSM endpoints are ready.
  # Without this, Terraform may launch the instance before the
  # endpoints are usable, and the SSM agent's first registration
  # attempt would fail. The agent retries, so it usually recovers,
  # but the explicit dependency makes the architecture intent
  # readable and the timing deterministic.
  depends_on = [
    aws_vpc_endpoint.ssm_interface,
    aws_vpc_endpoint.s3_gateway,
  ]
}
