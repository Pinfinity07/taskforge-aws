# Private image registry. ECS pulls with the execution role, so there is no password to store.
resource "aws_ecr_repository" "app" {
  for_each = toset(["server", "client"])

  name                 = "${var.project}/${each.key}"
  image_tag_mutability = "IMMUTABLE" # a tag always means the same image, so a rollback is exact
  force_delete         = true        # demo: destroy must not stop because images exist

  image_scanning_configuration {
    scan_on_push = true # basic scanning, free
  }
}

resource "aws_ecr_lifecycle_policy" "app" {
  for_each   = aws_ecr_repository.app
  repository = each.value.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the last 10 images"
      selection    = { tagStatus = "any", countType = "imageCountMoreThan", countNumber = 10 }
      action       = { type = "expire" }
    }]
  })
}
