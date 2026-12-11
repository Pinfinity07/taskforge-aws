# Printed after `terraform apply`. The main stack's backend config needs this name.
output "state_bucket" {
  value = aws_s3_bucket.tfstate.bucket
}
