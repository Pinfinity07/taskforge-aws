resource "aws_sns_topic" "alarms" {
  name = "${var.project}-alarms"
}

resource "aws_sns_topic_subscription" "email" {
  count     = var.alarm_email == "" ? 0 : 1
  topic_arn = aws_sns_topic.alarms.arn
  protocol  = "email"
  endpoint  = var.alarm_email
}

locals {
  alb_dims = { LoadBalancer = aws_lb.main.arn_suffix }
  api_dims = { LoadBalancer = aws_lb.main.arn_suffix, TargetGroup = aws_lb_target_group.server.arn_suffix }
  rds_dims = { DBInstanceIdentifier = aws_db_instance.main.identifier }

  alarms = {
    api-5xx = {
      why       = "The API is returning errors"
      namespace = "AWS/ApplicationELB", metric = "HTTPCode_Target_5XX_Count", dims = local.api_dims
      stat      = "Sum", op = "GreaterThanOrEqualToThreshold", threshold = 5, minutes = 1
    }
    api-unhealthy-tasks = {
      why       = "At least one API task is failing its health check"
      namespace = "AWS/ApplicationELB", metric = "UnHealthyHostCount", dims = local.api_dims
      stat      = "Maximum", op = "GreaterThanThreshold", threshold = 0, minutes = 2
    }
    api-slow = {
      why       = "95% of API requests should finish within a second"
      namespace = "AWS/ApplicationELB", metric = "TargetResponseTime", dims = local.api_dims
      stat      = "p95", op = "GreaterThanThreshold", threshold = 1, minutes = 5
    }
    db-cpu = {
      why       = "Database CPU is high"
      namespace = "AWS/RDS", metric = "CPUUtilization", dims = local.rds_dims
      stat      = "Average", op = "GreaterThanThreshold", threshold = 80, minutes = 5
    }
    db-connections = {
      why       = "Close to max_connections on db.t4g.micro (ADR 0008)"
      namespace = "AWS/RDS", metric = "DatabaseConnections", dims = local.rds_dims
      stat      = "Maximum", op = "GreaterThanThreshold", threshold = 45, minutes = 2
    }
    db-storage = {
      why       = "Under 2 GB of disk left"
      namespace = "AWS/RDS", metric = "FreeStorageSpace", dims = local.rds_dims
      stat      = "Minimum", op = "LessThanThreshold", threshold = 2 * 1024 * 1024 * 1024, minutes = 5
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "this" {
  for_each = local.alarms

  alarm_name          = "${var.project}-${each.key}"
  alarm_description   = each.value.why
  namespace           = each.value.namespace
  metric_name         = each.value.metric
  dimensions          = each.value.dims
  statistic           = startswith(each.value.stat, "p") ? null : each.value.stat
  extended_statistic  = startswith(each.value.stat, "p") ? each.value.stat : null
  comparison_operator = each.value.op
  threshold           = each.value.threshold
  period              = 60
  evaluation_periods  = each.value.minutes
  treat_missing_data  = "notBreaching" # no traffic is not an outage
  alarm_actions       = [aws_sns_topic.alarms.arn]
  ok_actions          = [aws_sns_topic.alarms.arn]
}

resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = var.project

  dashboard_body = jsonencode({
    widgets = [
      for i, w in [
        { title = "Requests and errors", stat = "Sum", metrics = [
          ["AWS/ApplicationELB", "RequestCount", "LoadBalancer", aws_lb.main.arn_suffix],
          [".", "HTTPCode_Target_5XX_Count", ".", "."],
          [".", "HTTPCode_ELB_5XX_Count", ".", "."],
        ] },
        { title = "API response time (p95)", stat = "p95", metrics = [
          ["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", aws_lb.main.arn_suffix, "TargetGroup", aws_lb_target_group.server.arn_suffix],
        ] },
        { title = "API tasks: healthy vs unhealthy", stat = "Maximum", metrics = [
          ["AWS/ApplicationELB", "HealthyHostCount", "LoadBalancer", aws_lb.main.arn_suffix, "TargetGroup", aws_lb_target_group.server.arn_suffix],
          [".", "UnHealthyHostCount", ".", ".", ".", "."],
        ] },
        { title = "Database", stat = "Average", metrics = [
          ["AWS/RDS", "CPUUtilization", "DBInstanceIdentifier", aws_db_instance.main.identifier],
          [".", "DatabaseConnections", ".", "."],
        ] },
        ] : {
        type       = "metric", x = (i % 2) * 12, y = floor(i / 2) * 6, width = 12, height = 6
        properties = { title = w.title, stat = w.stat, metrics = w.metrics, period = 60, region = var.region, view = "timeSeries" }
      }
    ]
  })
}
