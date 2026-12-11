variable "region" {
  description = "AWS region for the whole stack."
  type        = string
  default     = "ap-south-1"
}

variable "project" {
  description = "Name prefix for resources and the Project cost tag."
  type        = string
  default     = "task-manager"
}

variable "vpc_cidr" {
  description = "IP range for the whole VPC. /16 = 65,536 addresses, far more than needed, but subnets are carved from it."
  type        = string
  default     = "10.0.0.0/16"
}

variable "db_backup_retention_days" {
  description = "Days of automated RDS backups. An AWS free-plan account rejects anything above 1. Use 7+ on a paid account."
  type        = number
  default     = 1
}

variable "image_tag" {
  description = "Image tag the client and server services run. Set by scripts/deploy.sh."
  type        = string
}

variable "migrate_image_tag" {
  description = "Image tag for the migration task. Separate so a deploy can migrate with the new image while the services still run the old one."
  type        = string
}

variable "desired_count" {
  description = "Tasks per service. 2 puts one in each AZ."
  type        = number
  default     = 2
}

variable "db_pool_size" {
  description = "Max DB connections per server task."
  type        = number
  default     = 10
}

variable "alarm_email" {
  description = "Where CloudWatch alarms go. Empty = alarms still fire, but nobody is emailed."
  type        = string
  default     = ""
}
