# Bootstrap: creates the S3 bucket that stores Terraform state for the main stack.
#
# Chicken-and-egg: the main stack keeps its state in S3, but something has to create
# that bucket first. This tiny config does it, using LOCAL state (a file on your laptop).
# You apply it once and then leave it alone. It is never destroyed with the main stack.

terraform {
  # 1.10+ can lock state with a lockfile in S3 itself, so no DynamoDB table is needed.
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0" # any 6.x, never a surprise jump to 7.0
    }
  }
}

provider "aws" {
  region = var.region

  # Every resource this provider creates gets these tags automatically.
  # Lets you filter the bill by Project in Cost Explorer.
  default_tags {
    tags = {
      Project   = "task-manager"
      ManagedBy = "terraform"
      Stack     = "bootstrap"
    }
  }
}

# Reads "who am I" from AWS. Used to make the bucket name globally unique,
# because S3 bucket names are shared across ALL AWS accounts worldwide.
data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "tfstate" {
  bucket = "task-manager-tfstate-${data.aws_caller_identity.current.account_id}"

  # Losing this bucket means Terraform forgets everything it built.
  # prevent_destroy makes `terraform destroy` refuse to delete it.
  lifecycle {
    prevent_destroy = true
  }
}

# Keeps every old version of the state file, so a corrupted or bad state can be rolled back.
resource "aws_s3_bucket_versioning" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  versioning_configuration {
    status = "Enabled"
  }
}

# State can contain secrets (any password Terraform generates), so encrypt it at rest.
resource "aws_s3_bucket_server_side_encryption_configuration" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256" # S3-managed keys: free, unlike a custom KMS key
    }
  }
}

# Belt and braces: block every way this bucket could become public.
resource "aws_s3_bucket_public_access_block" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Old state versions pile up with versioning on. Delete versions older than 90 days
# so storage cost stays at a few cents.
resource "aws_s3_bucket_lifecycle_configuration" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  rule {
    id     = "expire-old-state-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}
