resource "random_id" "suffix" {
  byte_length = 4
}

locals {
  velero_bucket_name = var.create_velero_bucket ? aws_s3_bucket.velero[0].bucket : var.velero_bucket_name
}

resource "aws_s3_bucket" "velero" {
  count = var.create_velero_bucket ? 1 : 0

  bucket        = "${var.project_name}-velero-${random_id.suffix.hex}"
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "velero" {
  count = var.create_velero_bucket ? 1 : 0

  bucket                  = aws_s3_bucket.velero[0].id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
