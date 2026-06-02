resource "aws_s3_bucket" "output" {
  bucket = "gl-geojson-output-${terraform.workspace}"
  acl    = "private"

  versioning {
    enabled = true
  }

  lifecycle_rule {
    id      = "delete_old_versions"
    enabled = true
    prefix  = "customtiles/"

    // delete old files 7 days after they have been overwritten
    noncurrent_version_expiration {
      days = 7
    }
  }

  cors_rule {
    allowed_methods = ["GET"]
    allowed_origins = ["*"]
    expose_headers  = ["ETag"]
    max_age_seconds = 3000
  }
}

data "aws_iam_policy_document" "output" {
  statement {
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.output.arn}/*"]

    principals {
      type = "AWS"
      identifiers = [
        aws_cloudfront_origin_access_identity.output.iam_arn
      ]
    }
  }

  statement {
    actions = ["s3:ListBucket"]
    resources = [
      aws_s3_bucket.output.arn
    ]

    principals {
      type = "AWS"
      identifiers = [
        aws_cloudfront_origin_access_identity.output.iam_arn
      ]
    }
  }
}

resource "aws_s3_bucket_object" "blank_file" {
  bucket  = aws_s3_bucket.output.id
  key     = "blank.txt"
  content = ""
}

resource "aws_s3_bucket_policy" "output" {
  bucket = aws_s3_bucket.output.id
  policy = data.aws_iam_policy_document.output.json
}

resource "aws_s3_bucket_public_access_block" "output" {
  bucket = aws_s3_bucket.output.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_cloudfront_origin_access_identity" "output" {
  comment = "GeoJSON Vector Pipeline Output CloudFront OAI (${terraform.workspace})"
}
