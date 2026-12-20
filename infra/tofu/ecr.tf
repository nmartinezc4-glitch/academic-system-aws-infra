locals {
  name = "sistema-academico-iac"
}

resource "aws_ecr_repository" "this" {
  for_each             = toset(["app", "web"])
  name                 = "${local.name}/${each.key}"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }
}

resource "aws_ecr_lifecycle_policy" "this" {
  for_each   = aws_ecr_repository.this
  repository = each.value.name
  policy     = file("${path.module}/../ecr/lifecycle-policy.json")
}
