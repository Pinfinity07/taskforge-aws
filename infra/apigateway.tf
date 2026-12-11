# HTTPS without buying a domain (ADR 0009). ACM can't issue a certificate for an ALB's
# own hostname, but every API Gateway gets a working *.amazonaws.com one for free.
#
# The VPC link lets API Gateway reach a load balancer that has no public address,
# so nothing in this VPC accepts connections from the internet.

resource "aws_security_group" "vpc_link" {
  name        = "${var.project}-vpc-link"
  description = "API Gateway's way into the VPC: may only reach the ALB"
  vpc_id      = aws_vpc.main.id
}

resource "aws_vpc_security_group_egress_rule" "vpc_link_to_alb" {
  security_group_id            = aws_security_group.vpc_link.id
  description                  = "Forward to the ALB"
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
}

resource "aws_apigatewayv2_vpc_link" "main" {
  name               = var.project
  subnet_ids         = [for s in aws_subnet.private : s.id]
  security_group_ids = [aws_security_group.vpc_link.id]
}

resource "aws_apigatewayv2_api" "main" {
  name          = var.project
  protocol_type = "HTTP"
}

# One catch-all route: the ALB already decides what goes to the API and what to the client.
resource "aws_apigatewayv2_integration" "alb" {
  api_id                 = aws_apigatewayv2_api.main.id
  integration_type       = "HTTP_PROXY"
  integration_method     = "ANY"
  integration_uri        = aws_lb_listener.http.arn
  connection_type        = "VPC_LINK"
  connection_id          = aws_apigatewayv2_vpc_link.main.id
  payload_format_version = "1.0"
}

resource "aws_apigatewayv2_route" "default" {
  api_id    = aws_apigatewayv2_api.main.id
  route_key = "$default"
  target    = "integrations/${aws_apigatewayv2_integration.alb.id}"
}

# The stage named "$default" is served at the root, so the app's /assets and /api
# paths work unchanged. Any other name would put "/name" in front of every URL.
resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.main.id
  name        = "$default"
  auto_deploy = true

  # A public demo URL: cap what a stranger with a script can cost me.
  default_route_settings {
    throttling_rate_limit  = 100
    throttling_burst_limit = 200
  }
}
