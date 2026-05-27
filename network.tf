# ---------------------------------------------------------------------
# VPC
# ---------------------------------------------------------------------
# enable_dns_support + enable_dns_hostnames are BOTH required for
# interface endpoint private DNS to resolve service names like
# ssm.us-east-1.amazonaws.com to the endpoint's private IPs.
# This is the single most common "why doesn't SSM connect" cause.
# ---------------------------------------------------------------------
resource "aws_vpc" "lab" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.name_prefix}-vpc"
  }
}

# ---------------------------------------------------------------------
# Private subnet
# ---------------------------------------------------------------------
# map_public_ip_on_launch = false: belt-and-suspenders. Even if the
# instance launch config asks for a public IP, the subnet refuses.
# ---------------------------------------------------------------------
resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.lab.id
  cidr_block              = var.private_subnet_cidr
  availability_zone       = var.availability_zone
  map_public_ip_on_launch = false

  tags = {
    Name = "${var.name_prefix}-private-subnet"
    Tier = "private"
  }
}

# ---------------------------------------------------------------------
# Route table — intentionally minimal
# ---------------------------------------------------------------------
# Only the implicit local route (10.50.0.0/24 -> local) exists.
# No 0.0.0.0/0 entry. No IGW. No NAT. This is what makes the subnet
# truly private. Interface endpoints add their own routes via the
# Private DNS mechanism, not via this route table.
# ---------------------------------------------------------------------
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.lab.id

  tags = {
    Name = "${var.name_prefix}-private-rt"
  }
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}
