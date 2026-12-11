# Security groups: stateful firewalls attached to each network interface. Free.
#
# Routing decides WHERE traffic can go. Security groups decide WHO may talk to WHOM.
# Every subnet in a VPC can already route to every other one (the built-in "local"
# route), so the app in a public subnet can reach the DB in a private one. The DB's
# security group is what limits that to the API server only.
#
#   internet ──443──▶ CloudFront ──80──▶ alb ──80──▶ client
#                                           └─5003─▶ server ──3306──▶ db
#
# Rules reference other security groups, not IP addresses: "allow from anything
# wearing the alb security group". That keeps working as tasks get new IPs.
#
# Rules are separate resources (aws_vpc_security_group_*_rule) rather than inline
# blocks. This avoids a dependency cycle (alb needs server's id, server needs alb's id).
#
# Security groups are STATEFUL: if a request is allowed in, its response is allowed
# out automatically. So "egress" below only covers connections a resource STARTS.
#
# A security group created by Terraform has NO egress rules unless we add them
# (Terraform removes AWS's default allow-all). Everything outbound is explicit.

resource "aws_security_group" "alb" {
  name        = "${var.project}-alb"
  description = "Load balancer: public HTTP/HTTPS in, app containers out"
  vpc_id      = aws_vpc.main.id
}

resource "aws_security_group" "client" {
  name        = "${var.project}-client"
  description = "nginx client tasks: only reachable from the ALB"
  vpc_id      = aws_vpc.main.id
}

resource "aws_security_group" "server" {
  name        = "${var.project}-server"
  description = "API tasks: only reachable from the ALB, may reach the DB"
  vpc_id      = aws_vpc.main.id
}

resource "aws_security_group" "db" {
  name        = "${var.project}-db"
  description = "RDS MySQL: only reachable from API tasks"
  vpc_id      = aws_vpc.main.id
}

# ---------- ALB ----------

# The list of IP ranges CloudFront uses to reach origins, maintained by AWS.
# HTTPS ends at CloudFront, so nobody should be able to skip it and hit the ALB directly.
data "aws_ec2_managed_prefix_list" "cloudfront" {
  name = "com.amazonaws.global.cloudfront.origin-facing"
}

resource "aws_vpc_security_group_ingress_rule" "alb_from_cloudfront" {
  security_group_id = aws_security_group.alb.id
  description       = "HTTP from CloudFront only"
  prefix_list_id    = data.aws_ec2_managed_prefix_list.cloudfront.id
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_egress_rule" "alb_to_client" {
  security_group_id            = aws_security_group.alb.id
  description                  = "Forward to client tasks"
  referenced_security_group_id = aws_security_group.client.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
}

resource "aws_vpc_security_group_egress_rule" "alb_to_server" {
  security_group_id            = aws_security_group.alb.id
  description                  = "Forward /api to server tasks"
  referenced_security_group_id = aws_security_group.server.id
  ip_protocol                  = "tcp"
  from_port                    = 5003
  to_port                      = 5003
}

# ---------- Client (nginx) ----------

resource "aws_vpc_security_group_ingress_rule" "client_from_alb" {
  security_group_id            = aws_security_group.client.id
  description                  = "Only the ALB may reach nginx"
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
}

# Fargate pulls the image and ships logs through the task's own network interface,
# so the task needs outbound HTTPS to ECR and CloudWatch (no NAT, ADR 0003).
resource "aws_vpc_security_group_egress_rule" "client_https_out" {
  security_group_id = aws_security_group.client.id
  description       = "HTTPS out: ECR image pulls, CloudWatch logs"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

# ---------- Server (API) ----------

resource "aws_vpc_security_group_ingress_rule" "server_from_alb" {
  security_group_id            = aws_security_group.server.id
  description                  = "Only the ALB may reach the API"
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = 5003
  to_port                      = 5003
}

resource "aws_vpc_security_group_egress_rule" "server_https_out" {
  security_group_id = aws_security_group.server.id
  description       = "HTTPS out: ECR, SSM Parameter Store, CloudWatch logs"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "server_to_db" {
  security_group_id            = aws_security_group.server.id
  description                  = "MySQL to RDS"
  referenced_security_group_id = aws_security_group.db.id
  ip_protocol                  = "tcp"
  from_port                    = 3306
  to_port                      = 3306
}

# ---------- Database ----------

resource "aws_vpc_security_group_ingress_rule" "db_from_server" {
  security_group_id            = aws_security_group.db.id
  description                  = "Only API tasks may connect to MySQL"
  referenced_security_group_id = aws_security_group.server.id
  ip_protocol                  = "tcp"
  from_port                    = 3306
  to_port                      = 3306
}

# No egress rules for the DB: it never starts connections, and responses to
# allowed inbound connections are let out automatically (stateful).
