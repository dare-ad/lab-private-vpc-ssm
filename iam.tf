# ---------------------------------------------------------------------
# Trust policy: who can assume this role?
# ---------------------------------------------------------------------
# Only the EC2 service (ec2.amazonaws.com) can assume this role.
# When the instance launches, EC2 STS-AssumeRole's into this role on
# the instance's behalf and delivers temporary credentials via IMDS.
#
# This is why no human ever needs to handle credentials for the
# instance — no IAM user, no access keys, nothing to leak.
# ---------------------------------------------------------------------
data "aws_iam_policy_document" "ec2_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

# ---------------------------------------------------------------------
# The role itself
# ---------------------------------------------------------------------
resource "aws_iam_role" "ssm_instance_role" {
  name               = "${var.name_prefix}-ssm-instance-role"
  description        = "EC2 instance role for SSM Session Manager access"
  assume_role_policy = data.aws_iam_policy_document.ec2_trust.json

  tags = {
    Name = "${var.name_prefix}-ssm-instance-role"
  }
}

# ---------------------------------------------------------------------
# Attach AWS-managed AmazonSSMManagedInstanceCore
# ---------------------------------------------------------------------
# We attach by ARN, not by name, because the ARN is the canonical
# identifier. The policy itself is owned and maintained by AWS —
# they update it when they add new SSM capabilities, and your role
# automatically gets the updates without code changes.
#
# This is the entire IAM surface area for Session Manager. No custom
# policies needed.
# ---------------------------------------------------------------------
resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.ssm_instance_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# ---------------------------------------------------------------------
# Instance profile (the wrapper)
# ---------------------------------------------------------------------
# This is what gets attached to the EC2 instance. The role lives
# inside it. You cannot attach a role directly to an instance —
# only an instance profile.
# ---------------------------------------------------------------------
resource "aws_iam_instance_profile" "ssm_instance_profile" {
  name = "${var.name_prefix}-ssm-instance-profile"
  role = aws_iam_role.ssm_instance_role.name

  tags = {
    Name = "${var.name_prefix}-ssm-instance-profile"
  }
}
