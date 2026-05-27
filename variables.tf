variable "aws_region" {
  description = "AWS region for all lab resources"
  type        = string
  default     = "us-east-1"
}

variable "name_prefix" {
  description = "Prefix applied to resource names for easy identification and cleanup"
  type        = string
  default     = "lab-ssm"
}
