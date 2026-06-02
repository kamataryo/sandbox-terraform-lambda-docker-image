resource "aws_iam_role" "pipeline_state_machine" {
  name               = "geojson_pipeline_${terraform.workspace}"
  assume_role_policy = data.aws_iam_policy_document.sfn_assume_role.json
}

resource "aws_iam_role_policy" "pipeline_state_machine" {
  name = "geojson_pipeline_${terraform.workspace}"
  role = aws_iam_role.pipeline_state_machine.id

  policy = data.aws_iam_policy_document.pipeline_state_machine_inline.json
}

data "aws_iam_policy_document" "pipeline_state_machine_inline" {
  statement {
    sid = "1"

    actions = [
      "lambda:InvokeFunction"
    ]

    resources = [
      aws_lambda_function.convert_to_mbtiles.arn,
      aws_lambda_function.deploy_mbtiles_to_efs.arn,
      aws_lambda_function.convert_shapefile_to_geojson.arn,
      aws_lambda_function.convert_csv_to_geojson.arn,
      aws_lambda_function.stat_geojson.arn,
    ]
  }

  statement {
    sid = "2"

    actions = [
      "dynamodb:UpdateItem"
    ]

    resources = [
      "arn:aws:dynamodb:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:table/${local.dynamodb_tables.geojson_meta}"
    ]
  }
}

resource "aws_sfn_state_machine" "pipeline" {
  name     = "geojson_pipeline_${terraform.workspace}"
  role_arn = aws_iam_role.pipeline_state_machine.arn

  definition = templatefile(
    "${path.module}/state_machine.asl",
    {
      workspace               = terraform.workspace
      geojson_meta_table_name = local.dynamodb_tables.geojson_meta

      convert_to_mbtiles_lambda_name           = aws_lambda_function.convert_to_mbtiles.function_name,
      convert_shapefile_to_geojson_lambda_name = aws_lambda_function.convert_shapefile_to_geojson.function_name,
      convert_csv_to_geojson_lambda_name       = aws_lambda_function.convert_csv_to_geojson.function_name,
      deploy_mbtiles_to_efs_lambda_name        = aws_lambda_function.deploy_mbtiles_to_efs.function_name,
      stat_geojson_lambda_name                 = aws_lambda_function.stat_geojson.function_name,
    }
  )
}
