resource "aws_ecs_cluster" "main" {
  name = var.project

  setting {
    name  = "containerInsights"
    value = "disabled" # costs extra; the free ECS and ALB metrics are enough here
  }
}

resource "aws_cloudwatch_log_group" "app" {
  for_each = toset(["server", "client", "migrate"])

  name              = "/ecs/${var.project}/${each.key}"
  retention_in_days = 14 # the default is "never expire", which bills forever
}

locals {
  app_db_user = "task_app"

  db_env = [
    { name = "NODE_ENV", value = "production" },
    { name = "DB_HOST", value = aws_db_instance.main.address },
    { name = "DB_PORT", value = "3306" },
    { name = "DB_NAME", value = aws_db_instance.main.db_name },
    { name = "DB_SSL", value = "true" },
  ]

  log_config = {
    for name, group in aws_cloudwatch_log_group.app : name => {
      logDriver = "awslogs"
      options = {
        awslogs-group         = group.name
        awslogs-region        = var.region
        awslogs-stream-prefix = name
      }
    }
  }
}

# ---------- Task definitions: which image, how big, which settings ----------

resource "aws_ecs_task_definition" "server" {
  family                   = "${var.project}-server"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 256 # 0.25 vCPU
  memory                   = 512
  execution_role_arn       = aws_iam_role.app_execution.arn

  # ARM is ~20% cheaper than x86 on Fargate, and images build natively on an M-series Mac.
  runtime_platform {
    cpu_architecture        = "ARM64"
    operating_system_family = "LINUX"
  }

  container_definitions = jsonencode([{
    name         = "server"
    image        = "${aws_ecr_repository.app["server"].repository_url}:${var.image_tag}"
    essential    = true
    stopTimeout  = 30
    portMappings = [{ containerPort = 5003, protocol = "tcp" }]

    environment = concat(local.db_env, [
      { name = "DB_USER", value = local.app_db_user },
      { name = "DB_POOL_SIZE", value = tostring(var.db_pool_size) },
      { name = "APP_VERSION", value = var.image_tag },
    ])

    # ECS reads these when a task starts and passes them in. They never appear
    # in the image, the task definition or the Terraform state.
    secrets = [{ name = "DB_PASSWORD", valueFrom = aws_ssm_parameter.app_db_password.arn }]

    logConfiguration = local.log_config["server"]
  }])
}

resource "aws_ecs_task_definition" "client" {
  family                   = "${var.project}-client"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 256
  memory                   = 512
  execution_role_arn       = aws_iam_role.app_execution.arn

  runtime_platform {
    cpu_architecture        = "ARM64"
    operating_system_family = "LINUX"
  }

  container_definitions = jsonencode([{
    name             = "client"
    image            = "${aws_ecr_repository.app["client"].repository_url}:${var.image_tag}"
    essential        = true
    portMappings     = [{ containerPort = 80, protocol = "tcp" }]
    logConfiguration = local.log_config["client"]
  }])
}

# One-off task, started by scripts/migrate.sh before every deploy.
# The only thing that ever gets the RDS master password.
resource "aws_ecs_task_definition" "migrate" {
  family                   = "${var.project}-migrate"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 256
  memory                   = 512
  execution_role_arn       = aws_iam_role.migrate_execution.arn

  runtime_platform {
    cpu_architecture        = "ARM64"
    operating_system_family = "LINUX"
  }

  container_definitions = jsonencode([{
    name      = "migrate"
    image     = "${aws_ecr_repository.app["server"].repository_url}:${var.migrate_image_tag}"
    essential = true
    command   = ["npm", "run", "db:setup"]

    environment = concat(local.db_env, [{ name = "APP_DB_USER", value = local.app_db_user }])

    # RDS stores the secret as JSON; ":username::" picks one key out of it.
    secrets = [
      { name = "DB_USER", valueFrom = "${aws_db_instance.main.master_user_secret[0].secret_arn}:username::" },
      { name = "DB_PASSWORD", valueFrom = "${aws_db_instance.main.master_user_secret[0].secret_arn}:password::" },
      { name = "APP_DB_PASSWORD", valueFrom = aws_ssm_parameter.app_db_password.arn },
    ]

    logConfiguration = local.log_config["migrate"]
  }])
}

# ---------- Services: keep N copies running behind the load balancer ----------

resource "aws_ecs_service" "server" {
  name            = "server"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.server.arn
  desired_count   = var.desired_count
  launch_type     = "FARGATE"
  propagate_tags  = "SERVICE"

  # Rolling deploy: start new tasks first, never drop below the desired count.
  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200

  # If new tasks keep failing, put the previous version back without anyone being awake.
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  health_check_grace_period_seconds = 30
  wait_for_steady_state             = true

  network_configuration {
    subnets          = [for s in aws_subnet.public : s.id]
    security_groups  = [aws_security_group.server.id]
    assign_public_ip = true # how the task reaches ECR/SSM/CloudWatch without a NAT (ADR 0003)
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.server.arn
    container_name   = "server"
    container_port   = 5003
  }

  # ECS rejects a target group that no listener uses yet. The role policies must
  # exist before a task starts, or it can't read its secrets.
  depends_on = [aws_lb_listener_rule.api, aws_iam_role_policy.app_secrets, aws_iam_role_policy_attachment.execution]
}

resource "aws_ecs_service" "client" {
  name            = "client"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.client.arn
  desired_count   = var.desired_count
  launch_type     = "FARGATE"
  propagate_tags  = "SERVICE"

  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  health_check_grace_period_seconds = 30
  wait_for_steady_state             = true

  network_configuration {
    subnets          = [for s in aws_subnet.public : s.id]
    security_groups  = [aws_security_group.client.id]
    assign_public_ip = true
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.client.arn
    container_name   = "client"
    container_port   = 80
  }

  depends_on = [aws_lb_listener.http, aws_iam_role_policy_attachment.execution]
}
