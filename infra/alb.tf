resource "aws_lb" "main" {
  name                       = var.project
  load_balancer_type         = "application"
  security_groups            = [aws_security_group.alb.id]
  internal                   = true # no public address; API Gateway reaches it over the VPC link
  subnets                    = [for s in aws_subnet.private : s.id]
  drop_invalid_header_fields = true
}

resource "aws_lb_target_group" "server" {
  name                 = "${var.project}-server"
  vpc_id               = aws_vpc.main.id
  target_type          = "ip" # Fargate tasks register by IP, there is no instance
  port                 = 5003
  protocol             = "HTTP"
  deregistration_delay = 30 # seconds to finish in-flight requests before a task goes

  health_check {
    path                = "/api/health" # does not touch the DB, on purpose (ADR 0006)
    interval            = 10
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }
}

resource "aws_lb_target_group" "client" {
  name                 = "${var.project}-client"
  vpc_id               = aws_vpc.main.id
  target_type          = "ip"
  port                 = 80
  protocol             = "HTTP"
  deregistration_delay = 30

  health_check {
    path                = "/"
    interval            = 10
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.client.arn
  }
}

resource "aws_lb_listener_rule" "api" {
  listener_arn = aws_lb_listener.http.arn
  priority     = 10

  condition {
    path_pattern {
      values = ["/api/*"]
    }
  }

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.server.arn
  }
}
