# RDS MySQL: a managed database. AWS runs the server, patches it, takes backups,
# and replaces broken hardware. We only see a hostname and port.
#
# COSTS MONEY while it exists (~$0.02/hour for db.t4g.micro + 20 GB). Apply it for a
# work session, destroy it after. See ADR 0002 for why single-AZ is a deliberate choice.

# Which subnets RDS may place the database in. RDS requires at least two AZs here,
# even for single-AZ, so it has somewhere to go if we later turn on Multi-AZ.
resource "aws_db_subnet_group" "main" {
  name       = "${var.project}-db"
  subnet_ids = [for s in aws_subnet.private : s.id]
}

# RDS leaves this OFF by default on 8.4 (I checked), so a client could still connect
# without encryption. Turn it into a rule instead of relying on the app's settings.
resource "aws_db_parameter_group" "main" {
  name   = "${var.project}-mysql84"
  family = "mysql8.4"

  parameter {
    name  = "require_secure_transport"
    value = "1"
  }
}

resource "aws_db_instance" "main" {
  identifier = "${var.project}-db"

  engine         = "mysql"
  engine_version = "8.4" # same major version as the Compose stack and CI
  instance_class = "db.t4g.micro"

  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true # uses the free AWS-managed key

  db_name  = "task_manager"
  username = "admin"

  # RDS generates the master password, stores it in Secrets Manager and can rotate it.
  # Terraform never sees it, so it never lands in the state file (ADR 0005).
  manage_master_user_password = true

  parameter_group_name = aws_db_parameter_group.main.name

  # Network: private subnets only, and only the API's security group may connect.
  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.db.id]
  publicly_accessible    = false
  multi_az               = false # ADR 0002: budget choice; flip to true for failover

  # Automated daily backups + point-in-time restore within this window.
  backup_retention_period = var.db_backup_retention_days

  # This is a throwaway demo environment, destroyed after every session.
  # A real production database would flip all three of these.
  deletion_protection      = false
  skip_final_snapshot      = true # a final snapshot would keep billing after destroy
  delete_automated_backups = true

  # Apply setting changes now, not in the next maintenance window.
  apply_immediately          = true
  auto_minor_version_upgrade = true
}
