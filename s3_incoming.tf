resource "aws_s3_bucket" "incoming" {
  bucket = "gl-geojson-incoming-${terraform.workspace}"
  acl    = "private"
}

resource "aws_s3_bucket" "incoming_dashboard" {
  bucket = "geolonia-geojson-${local.stage_identifier}"
  acl    = "private"
  cors_rule {
    allowed_headers = ["*"]
    allowed_methods = ["PUT", "GET"]
    allowed_origins = ["*"]
    max_age_seconds = 60
  }
}

resource "aws_lambda_permission" "incoming_trigger_sfn" {
  statement_id  = "AllowExecutionFromS3Bucket"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.trigger_sfn.arn
  principal     = "s3.amazonaws.com"
  source_arn    = aws_s3_bucket.incoming.arn
}

resource "aws_lambda_permission" "incoming_dashboard_trigger_sfn" {
  statement_id  = "AllowExecutionFromS3Bucket_dashboard"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.trigger_sfn.arn
  principal     = "s3.amazonaws.com"
  source_arn    = aws_s3_bucket.incoming_dashboard.arn
}

resource "aws_s3_bucket_notification" "geojson_uploaded" {
  bucket = aws_s3_bucket.incoming.id

  lambda_function {
    lambda_function_arn = aws_lambda_function.trigger_sfn.arn
    events              = ["s3:ObjectCreated:*"]
    filter_prefix       = "geojson/"
  }

  lambda_function {
    lambda_function_arn = aws_lambda_function.trigger_sfn.arn
    events              = ["s3:ObjectCreated:*"]
    filter_prefix       = "mbtiles-upload/"
  }

  depends_on = [aws_lambda_permission.incoming_trigger_sfn]
}

resource "aws_s3_bucket_notification" "geojson_uploaded_dashboard" {
  bucket = aws_s3_bucket.incoming_dashboard.id

  lambda_function {
    lambda_function_arn = aws_lambda_function.trigger_sfn.arn
    events              = ["s3:ObjectCreated:*"]
    filter_prefix       = "geojson/"
  }

  lambda_function {
    lambda_function_arn = aws_lambda_function.trigger_sfn.arn
    events              = ["s3:ObjectCreated:*"]
    filter_prefix       = "mbtiles-upload/"
  }

  depends_on = [aws_lambda_permission.incoming_dashboard_trigger_sfn]
}
