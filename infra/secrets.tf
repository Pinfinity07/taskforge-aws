# The password the API logs in to MySQL with (a user that can't change the schema).
#
# "ephemeral" + "value_wo" (write-only) means Terraform generates it and sends it to
# SSM, but never writes it to the state file. Bump the version to rotate it.
ephemeral "random_password" "app_db" {
  length  = 32
  special = false
}

resource "aws_ssm_parameter" "app_db_password" {
  name             = "/${var.project}/db/app-password"
  description      = "MySQL password for the API's least-privilege user"
  type             = "SecureString"
  value_wo         = ephemeral.random_password.app_db.result
  value_wo_version = 1
}
