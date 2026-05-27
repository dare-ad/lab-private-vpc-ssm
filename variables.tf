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

variable "vpc_cidr" {
  description = "CIDR block for the lab VPC. /24 is plenty — we only need one subnet."
  type        = string
  default     = "10.50.0.0/24"
}

variable "private_subnet_cidr" {
  description = "CIDR for the single private subnet. Sub-allocation of vpc_cidr."
  type        = string
  default     = "10.50.0.0/26"
}

variable "availability_zone" {
  description = "AZ for the private subnet. Pinning to a single AZ keeps this lab simple and cheap (multi-AZ endpoints would double endpoint cost)."
  type        = string
  default     = "us-east-1a"
}
