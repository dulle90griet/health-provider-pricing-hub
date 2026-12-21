#######################################
## PDF GENERATION
#######################################
resource "aws_s3_bucket" "pdf" {
  # count = var.ENVIRONMENT == "prod" ? 0 : 1
  bucket_prefix = "${var.PREFIX}-${var.ENVIRONMENT}-pdf-outputs"
}

resource "aws_s3_bucket_public_access_block" "pdf" {
  bucket                  = aws_s3_bucket.pdf.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "pdf" {
  bucket = aws_s3_bucket.pdf.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "pdf" {
  bucket = aws_s3_bucket.pdf.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
      # kms_master_key_id = local.pdf_kms_key_arn
      kms_master_key_id = aws_kms_key.pdf.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "pdf" {
  bucket = aws_s3_bucket.pdf.id

  rule {
    id     = "expire-generated-pdfs"
    status = "Enabled"
    filter {
      prefix = var.PDF_KEY_PREFIX
    }
    expiration {
      days = 1
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }
}
