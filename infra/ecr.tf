#######################################
## PDF GENERATION
#######################################
resource "aws_ecr_repository" "pdf_renderer" {
  count = var.ENVIRONMENT == "shared" ? 1 : 0

  name                 = "${var.PREFIX}-pdf-renderer"
  image_tag_mutability = "IMMUTABLE_WITH_EXCLUSION"

  image_tag_mutability_exclusion_filter {
    filter      = "latest"
    filter_type = "WILDCARD"
  }

  image_scanning_configuration {
    scan_on_push = true
  }
}

data "aws_ecr_repository" "pdf_renderer" {
  count = var.ENVIRONMENT == "shared" ? 0 : 1

  name = "${var.PREFIX}-pdf-renderer"
}

resource "aws_ecr_lifecycle_policy" "pdf_renderer" {
  count      = var.ENVIRONMENT == "shared" ? 1 : 0
  repository = aws_ecr_repository.pdf_renderer[0].name
  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the last 10 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 10
      }
      action = { type = "expire" }
    }]
  })
}

locals {
  pdf_ecr_repository_url = var.ENVIRONMENT == "shared" ? aws_ecr_repository.pdf_renderer[0].repository_url : data.aws_ecr_repository.pdf_renderer[0].repository_url
}
