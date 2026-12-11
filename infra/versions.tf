# Main stack: everything the app runs on. Created for work/demo sessions, destroyed after.

terraform {
  # 1.11+ has write-only arguments, which keep the app's DB password out of state.
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
  }

  # Where this stack's state lives: the bucket made by infra/bootstrap.
  # Backend blocks are read before anything else, so they can't use variables.
  # The bucket name includes the account ID, so it's passed in at init instead:
  #   terraform init -backend-config="bucket=$(terraform -chdir=bootstrap output -raw state_bucket)"
  backend "s3" {
    key          = "main/terraform.tfstate" # path of the state file inside the bucket
    region       = "ap-south-1"
    encrypt      = true
    use_lockfile = true # writes a .tflock file next to the state so two runs can't overlap
  }
}
