output "url" {
  value = "https://${aws_cloudfront_distribution.main.domain_name}"
}

output "alb_dns" {
  description = "Not reachable directly: its security group only allows CloudFront."
  value       = aws_lb.main.dns_name
}

output "db_endpoint" {
  description = "Only reachable inside the VPC."
  value       = aws_db_instance.main.address
}

output "ecr" {
  value = { for name, repo in aws_ecr_repository.app : name => repo.repository_url }
}

# Read by scripts/migrate.sh to start the one-off task.
output "migrate" {
  value = {
    cluster         = aws_ecs_cluster.main.name
    task_definition = aws_ecs_task_definition.migrate.arn
    subnets         = join(",", [for s in aws_subnet.public : s.id])
    security_group  = aws_security_group.server.id
    log_group       = aws_cloudwatch_log_group.app["migrate"].name
  }
}

output "image_tag" {
  value = var.image_tag
}
