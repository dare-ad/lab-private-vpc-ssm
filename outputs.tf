output "vpc_id" {
  description = "Lab VPC ID"
  value       = aws_vpc.lab.id
}

output "private_subnet_id" {
  description = "Private subnet ID (single AZ)"
  value       = aws_subnet.private.id
}

output "instance_sg_id" {
  description = "Security group to attach to the lab EC2 instance"
  value       = aws_security_group.instance.id
}

output "interface_endpoint_ids" {
  description = "Map of SSM-family interface endpoint IDs by service"
  value       = { for k, v in aws_vpc_endpoint.ssm_interface : k => v.id }
}

output "s3_gateway_endpoint_id" {
  description = "S3 gateway endpoint ID"
  value       = aws_vpc_endpoint.s3_gateway.id
}

output "instance_id" {
  description = "Private EC2 instance ID — use this for Session Manager startup"
  value       = aws_instance.private.id
}

output "instance_private_ip" {
  description = "Private IP of the lab instance (will be in 10.50.0.0/26)"
  value       = aws_instance.private.private_ip
}

output "session_log_group_name" {
  description = "CloudWatch log group capturing SSM session activity"
  value       = aws_cloudwatch_log_group.session_logs.name
}

output "session_logs_kms_key_arn" {
  description = "Customer-managed KMS key encrypting session logs at rest"
  value       = aws_kms_key.session_logs.arn
}
