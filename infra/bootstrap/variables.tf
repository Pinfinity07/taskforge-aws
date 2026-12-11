variable "region" {
  description = "AWS region for the state bucket. Same region as the rest of the stack."
  type        = string
  default     = "ap-south-1" # Mumbai, where the old EC2 deploy ran
}
