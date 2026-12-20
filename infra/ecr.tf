#######################################
## PDF GENERATION
#######################################
resource "aws_ecr_repository" "pdf_renderer" {
  name                 = "${var.PREFIX}-${var.ENVIRONMENT}-pdf-renderer"
  image_tag_mutability = "IMMUTABLE_WITH_EXCLUSION"

  image_tag_mutability_exclusion_filter {
    filter      = "latest"
    filter_type = "WILDCARD"
  }

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "pdf_renderer" {
  repository = aws_ecr_repository.pdf_renderer.name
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
