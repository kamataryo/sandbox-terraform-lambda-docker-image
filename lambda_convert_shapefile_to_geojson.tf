data "archive_file" "convert_shapefile_to_geojson_code" {
  type        = "zip"
  source_dir  = "${path.module}/out/lambda/convert_shapefile_to_geojson/"
  output_path = "${path.module}/out/lambda/convert_shapefile_to_geojson.zip"
}

resource "aws_ecr_repository" "convert_shapefile_to_geojson" {
  name = "gvp_convert_shapefile_to_geojson_${terraform.workspace}"

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "null_resource" "convert_shapefile_to_geojson_image_build" {
  triggers = {
    always_run = "${timestamp()}"
  }

  provisioner "local-exec" {
    on_failure = "fail"

    command = <<-EOL
      pushd src/convert_shapefile_to_geojson
      cp ../../out/lambda/convert_shapefile_to_geojson/index.js ./
      cp -r ../../out/tippecanoe/node_modules ./node_modules
      aws ecr get-login-password --region ${data.aws_region.current.name} | \
        docker login --username AWS --password-stdin ${data.aws_caller_identity.current.account_id}.dkr.ecr.${data.aws_region.current.name}.amazonaws.com
      docker build -t gdal_builder:latest .
      docker tag gdal_builder:latest ${aws_ecr_repository.convert_shapefile_to_geojson.repository_url}
      docker push ${aws_ecr_repository.convert_shapefile_to_geojson.repository_url}
      popd
    EOL
  }
}

resource "aws_lambda_function" "convert_shapefile_to_geojson" {
    depends_on = [
    null_resource.convert_shapefile_to_geojson_image_build,
  ]

  package_type  = "Image"
  image_uri     = "${aws_ecr_repository.convert_shapefile_to_geojson.repository_url}:latest"
  function_name = "gvp_convert_shapefile_to_geojson_${terraform.workspace}"
  role          = aws_iam_role.convert_shapefile_to_geojson.arn

  memory_size = 1024
  timeout     = 600

  environment {
    variables = {
      AWS_NODEJS_CONNECTION_REUSE_ENABLED = 1

      INTERIM_BUCKET = aws_s3_bucket.incoming.id
    }
  }
}

resource "aws_iam_role" "convert_shapefile_to_geojson" {
  name               = "gl_gvp_convert_shapefile_to_geojson_${terraform.workspace}"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

resource "aws_iam_role_policy_attachment" "convert_shapefile_to_geojson_basic_exec" {
  role       = aws_iam_role.convert_shapefile_to_geojson.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "convert_shapefile_to_geojson" {
  name = "convert_shapefile_to_geojson"
  role = aws_iam_role.convert_shapefile_to_geojson.name

  policy = data.aws_iam_policy_document.convert_shapefile_to_geojson_inline.json
}

data "aws_iam_policy_document" "convert_shapefile_to_geojson_inline" {
  statement {
    sid = "1"

    actions = [
      "s3:GetObject"
    ]

    resources = [
      "${aws_s3_bucket.incoming.arn}/geojson/*",
      "${aws_s3_bucket.incoming_dashboard.arn}/geojson/*",
    ]
  }

  statement {
    sid = "2"

    actions = [
      "s3:PutObject"
    ]

    resources = [
      "${aws_s3_bucket.incoming.arn}/geojson-process/*",
      "${aws_s3_bucket.incoming_dashboard.arn}/geojson-process/*",
    ]
  }
}

resource "aws_cloudwatch_log_group" "convert_shapefile_to_geojson" {
  name              = "/aws/lambda/${aws_lambda_function.convert_shapefile_to_geojson.function_name}"
  retention_in_days = 7
}
