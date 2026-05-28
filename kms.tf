# ---------------------------------------------------------------------
# Caller account ID — needed for the KMS key policy below
# ---------------------------------------------------------------------
data "aws_caller_identity" "current" {}

# ---------------------------------------------------------------------
# KMS key policy
# ---------------------------------------------------------------------
# A KMS key with NO policy is unusable — even by its owner. The root
# user statement is the "escape hatch" that lets the account
# administrator manage the key (and prevents you from locking
# yourself out, which is a recoverable but painful mistake).
#
# The CloudWatch Logs statement is the operative grant: it lets the
# CloudWatch Logs service in this region encrypt data on behalf of
# our specific log group. The Condition block is what makes this
# secure — without it, ANY log group in the account could ride this
# key, which would violate least privilege.
# ---------------------------------------------------------------------
data "aws_iam_policy_document" "session_logs_key" {
  # Account root: full key administration
  statement {
    sid    = "EnableRootAccountManagement"
    effect = "Allow"
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
    actions   = ["kms:*"]
    resources = ["*"]
  }

  # CloudWatch Logs: encrypt/decrypt on behalf of our log group
  statement {
    sid    = "AllowCloudWatchLogsToUseTheKey"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["logs.${var.aws_region}.amazonaws.com"]
    }
    actions = [
      "kms:Encrypt",
      "kms:Decrypt",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:DescribeKey",
    ]
    resources = ["*"]

    condition {
      test     = "ArnEquals"
      variable = "kms:EncryptionContext:aws:logs:arn"
      values   = ["arn:aws:logs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:log-group:/lab/ssm/session-logs"]
    }
  }

  # Instance role: Session Manager agent needs to encrypt session
  # output before shipping to the log group. Without this, the agent's
  # preflight check fails with "encryption is not set up on the
  # selected CloudWatch Logs log group" � even though the log group
  # IS encrypted, because KMS resource policies are mandatory for
  # principals OTHER than the AWS service writing on their behalf.
  statement {
    sid    = "AllowInstanceRoleToUseTheKey"
    effect = "Allow"
    principals {
      type        = "AWS"
      identifiers = [aws_iam_role.ssm_instance_role.arn]
    }
    actions = [
      "kms:Encrypt",
      "kms:Decrypt",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:DescribeKey",
    ]
    resources = ["*"]
  }
}

# ---------------------------------------------------------------------
# Customer-managed KMS key (CMK) for session log encryption
# ---------------------------------------------------------------------
# deletion_window_in_days = 7: minimum allowed. Lab cleanup matters;
# we don't want a 30-day pending-deletion key sitting in the account
# after destroy. (In prod, 30 days is the AWS recommended default
# because key deletion is irreversible.)
#
# enable_key_rotation = true: AWS automatically rotates the
# underlying key material yearly. This is a no-brainer best practice
# and a NIST 800-53 SC-12 control point.
# ---------------------------------------------------------------------
resource "aws_kms_key" "session_logs" {
  description             = "CMK for SSM Session Manager log encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.session_logs_key.json

  tags = {
    Name = "${var.name_prefix}-session-logs-cmk"
  }
}

# ---------------------------------------------------------------------
# Friendly alias for the key
# ---------------------------------------------------------------------
# Keys are referenced by their UUID by default, which is unreadable.
# An alias gives you alias/lab-ssm-session-logs in the console and
# CLI — much easier to identify in audit reviews.
# ---------------------------------------------------------------------
resource "aws_kms_alias" "session_logs" {
  name          = "alias/${var.name_prefix}-session-logs"
  target_key_id = aws_kms_key.session_logs.key_id
}
