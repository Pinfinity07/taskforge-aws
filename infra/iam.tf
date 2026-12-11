data "aws_iam_policy_document" "ecs_tasks_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

# EXECUTION role: used by ECS itself to start a task (pull image, read secrets, write logs).
# The app code can't use it. There is no TASK role, because the app calls no AWS APIs.
#
# One per job, so the API's tasks can't be given the RDS master password.
resource "aws_iam_role" "app_execution" {
  name               = "${var.project}-app-execution"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume.json
}

resource "aws_iam_role" "migrate_execution" {
  name               = "${var.project}-migrate-execution"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume.json
}

resource "aws_iam_role_policy_attachment" "execution" {
  for_each = {
    app     = aws_iam_role.app_execution.name
    migrate = aws_iam_role.migrate_execution.name
  }

  role       = each.value
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

data "aws_iam_policy_document" "read_app_password" {
  statement {
    actions   = ["ssm:GetParameters"]
    resources = [aws_ssm_parameter.app_db_password.arn]
  }
}

data "aws_iam_policy_document" "read_master_secret" {
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [aws_db_instance.main.master_user_secret[0].secret_arn]
  }
}

resource "aws_iam_role_policy" "app_secrets" {
  name   = "read-app-db-password"
  role   = aws_iam_role.app_execution.id
  policy = data.aws_iam_policy_document.read_app_password.json
}

resource "aws_iam_role_policy" "migrate_app_password" {
  name   = "read-app-db-password"
  role   = aws_iam_role.migrate_execution.id
  policy = data.aws_iam_policy_document.read_app_password.json
}

resource "aws_iam_role_policy" "migrate_master" {
  name   = "read-rds-master-secret"
  role   = aws_iam_role.migrate_execution.id
  policy = data.aws_iam_policy_document.read_master_secret.json
}
