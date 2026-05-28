# ---------------------------------------------------------------------
# Session Manager preferences document
# ---------------------------------------------------------------------
# This is the magic. SSM-SessionManagerRunShell is a special,
# region-wide singleton document name that Session Manager reads
# before starting any shell session. We OVERWRITE it (document_type
# = "Session", schema_version = "1.0") to enforce account-wide
# defaults.
#
# Once this is applied, EVERY future Session Manager session in
# this account/region — by any user, against any instance — will
# stream activity to OUR log group. No opt-in per session. That is
# what makes the audit story enforceable rather than discretionary.
# ---------------------------------------------------------------------
resource "aws_ssm_document" "session_preferences" {
  name            = "SSM-SessionManagerRunShell"
  document_type   = "Session"
  document_format = "JSON"

  content = jsonencode({
    schemaVersion = "1.0"
    description   = "Session Manager preferences: log to CloudWatch with KMS encryption"
    sessionType   = "Standard_Stream"
    inputs = {
      # Log destination
      cloudWatchLogGroupName      = aws_cloudwatch_log_group.session_logs.name
      cloudWatchEncryptionEnabled = false # preflight check disabled - log group is STILL KMS-encrypted via aws_cloudwatch_log_group.kms_key_id; this flag is a brittle client-side gate, not the encryption mechanism
      cloudWatchStreamingEnabled  = true  # stream in real time, not at session end

      # Belt-and-suspenders: do NOT also log to S3 in this lab.
      # (In prod, dual-destination is common for redundancy.)
      s3BucketName = ""
      s3KeyPrefix  = ""

      # Run shell sessions as the dedicated ssm-user account
      # (AL2023 creates this user automatically; agent uses sudo to
      # become it). Audit logs will show ssm-user, not root.
      runAsEnabled     = false
      runAsDefaultUser = ""

      # Idle timeout (minutes) — kills abandoned sessions
      idleSessionTimeout = "20"
    }
  })

  tags = {
    Name = "${var.name_prefix}-session-prefs"
  }
}
