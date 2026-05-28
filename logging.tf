# ---------------------------------------------------------------------
# CloudWatch log group for SSM session activity
# ---------------------------------------------------------------------
# retention_in_days = 30: lab-appropriate. In a real GovCloud env
# you'd hit 90/365/2557 days depending on the customer's data
# classification. AU-11 (Audit Record Retention) dictates this in
# NIST 800-53.
#
# kms_key_id: this is what makes the log group encrypted at rest with
# OUR key, not the AWS-managed default. The CloudWatch Logs service
# uses the key (via the policy we built in kms.tf) for every log
# event delivered.
# ---------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "session_logs" {
  name              = "/lab/ssm/session-logs"
  retention_in_days = 30
  kms_key_id        = aws_kms_key.session_logs.arn

  tags = {
    Name = "${var.name_prefix}-session-logs"
  }
}

# ---------------------------------------------------------------------
# Extend the instance role to write to the encrypted log group
# ---------------------------------------------------------------------
# AmazonSSMManagedInstanceCore (attached in iam.tf) grants log:*
# only against AWS-managed paths. To write to OUR log group we need
# explicit permission. We also need kms:GenerateDataKey on our CMK
# so the agent can request a data encryption key for log puts.
#
# DescribeLogGroups is added as a separate statement scoped to "*"
# because it is a list-style API call that cannot be ARN-scoped.
# The SSM agent calls it during session-init; without it, log
# streaming silently fails (no error, no streams created). This
# was the Phase 5 RCA finding.
# ---------------------------------------------------------------------
data "aws_iam_policy_document" "session_log_writer" {
  statement {
    sid    = "WriteToSessionLogGroup"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams",
    ]
    resources = [
      "${aws_cloudwatch_log_group.session_logs.arn}:*",
    ]
  }

  statement {
    sid    = "DescribeAllLogGroupsForDiscovery"
    effect = "Allow"
    actions = [
      "logs:DescribeLogGroups",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "UseSessionLogsCmk"
    effect = "Allow"
    actions = [
      "kms:GenerateDataKey",
      "kms:Decrypt",
    ]
    resources = [aws_kms_key.session_logs.arn]
  }
}

resource "aws_iam_policy" "session_log_writer" {
  name        = "${var.name_prefix}-session-log-writer"
  description = "Allows the lab instance to ship SSM session logs to CloudWatch"
  policy      = data.aws_iam_policy_document.session_log_writer.json
}

resource "aws_iam_role_policy_attachment" "session_log_writer" {
  role       = aws_iam_role.ssm_instance_role.name
  policy_arn = aws_iam_policy.session_log_writer.arn
}
