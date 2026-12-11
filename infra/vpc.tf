# Network layout. Everything in this file is free: VPCs, subnets, route tables and
# internet gateways cost nothing. Cost starts with what we put INSIDE them.
#
#   VPC 10.0.0.0/16
#   ├── public  10.0.0.0/24  (AZ a)  ─┐  route 0.0.0.0/0 → internet gateway
#   ├── public  10.0.1.0/24  (AZ b)  ─┘  ECS tasks live here
#   ├── private 10.0.10.0/24 (AZ a)  ─┐  no route to the internet at all
#   └── private 10.0.11.0/24 (AZ b)  ─┘  RDS and the internal ALB live here

# Ask AWS which availability zones this region has, instead of hardcoding names.
data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  # Two AZs: the ALB requires subnets in at least two, and RDS subnet groups do too.
  azs = slice(data.aws_availability_zones.available.names, 0, 2)

  # cidrsubnet(range, newbits, netnum) carves a smaller block out of the VPC range.
  # /16 + 8 bits = /24 (256 addresses each). netnum picks which /24.
  public_subnets = {
    for i, az in local.azs : az => cidrsubnet(var.vpc_cidr, 8, i) # 10.0.0.0/24, 10.0.1.0/24
  }
  private_subnets = {
    for i, az in local.azs : az => cidrsubnet(var.vpc_cidr, 8, i + 10) # 10.0.10.0/24, 10.0.11.0/24
  }
}

resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr

  # Needed so RDS endpoints like xyz.rds.amazonaws.com resolve inside the VPC.
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "${var.project}-vpc" }
}

# The VPC's door to the internet. Without it, nothing in the VPC can reach out or be reached.
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "${var.project}-igw" }
}

# ---------- Public subnets ----------

# for_each creates one subnet per entry in the map, keyed by AZ name.
resource "aws_subnet" "public" {
  for_each = local.public_subnets

  vpc_id            = aws_vpc.main.id
  availability_zone = each.key
  cidr_block        = each.value

  # We assign public IPs explicitly on ECS tasks instead (ADR 0003), so keep this off.
  map_public_ip_on_launch = false

  tags = { Name = "${var.project}-public-${each.key}" }
}

# A subnet is "public" only because its route table sends 0.0.0.0/0 to the internet gateway.
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0" # "everything not inside the VPC"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = { Name = "${var.project}-public-rt" }
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# ---------- Private subnets ----------

resource "aws_subnet" "private" {
  for_each = local.private_subnets

  vpc_id            = aws_vpc.main.id
  availability_zone = each.key
  cidr_block        = each.value

  tags = { Name = "${var.project}-private-${each.key}" }
}

# No 0.0.0.0/0 route here, and no NAT gateway (ADR 0003). Traffic can only stay
# inside the VPC, which is all RDS needs: the app reaches it from the public subnets.
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "${var.project}-private-rt" }
}

resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}
