{
  "Comment": "Vector Tile Pipeline (${workspace})",
  "StartAt": "Update GeoJSON Meta (progress)",
  "States": {
    "Update GeoJSON Meta (progress)": {
      "Type": "Task",
      "Resource": "arn:aws:states:::dynamodb:updateItem",
      "Parameters": {
        "TableName": "${geojson_meta_table_name}",
        "Key": {
          "geojsonId": { "S.$": "$.geojsonId" }
        },
        "UpdateExpression": "SET gvp_source = :source, gvp_status = :status, gvp_start_at = :now, updateAt = :now REMOVE gvp_finish_at",
        "ExpressionAttributeValues": {
          ":source": { "S.$": "$.sourceBucketName" },
          ":status": { "S": "progress" },
          ":now": { "S.$": "$$.State.EnteredTime" }
        }
      },
      "ResultPath": null,
      "Next": "Determine Entry Point"
    },
    "Determine Entry Point": {
      "Type": "Choice",
      "Choices": [
        {
          "Variable": "$.mbtiles",
          "IsPresent": true,
          "Next": "Deploy MBTiles to EFS"
        },
        {
          "Variable": "$.geojson",
          "IsPresent": true,
          "Next": "Stat GeoJSON"
        },
        {
          "Variable": "$.csv",
          "IsPresent": true,
          "Next": "CSV to GeoJSON"
        },
        {
          "Variable": "$.shp",
          "IsPresent": true,
          "Next": "Shapefile to GeoJSON"
        }
      ]
    },
    "Stat GeoJSON": {
      "Type": "Task",
      "Resource": "arn:aws:states:::lambda:invoke",
      "Parameters": {
        "FunctionName": "${stat_geojson_lambda_name}",
        "Payload": {
          "bucketName.$": "$.geojson.bucketName",
          "key.$": "$.geojson.key"
        }
      },
      "ResultPath": "$.geojson",
      "ResultSelector": {
        "bucketName.$": "$.Payload.bucketName",
        "key.$": "$.Payload.key",
        "stat.$": "$.Payload.geojsonStat"
      },
      "Catch": [{
        "ErrorEquals": ["States.ALL"],
        "ResultPath": "$.error",
        "Next": "GeoJSON to MBTiles"
      }],
      "Next": "Update GeoJSON Meta (stat)"
    },
    "Update GeoJSON Meta (stat)": {
      "Type": "Task",
      "Resource": "arn:aws:states:::dynamodb:updateItem",
      "Parameters": {
        "TableName": "${geojson_meta_table_name}",
        "Key": {
          "geojsonId": { "S.$": "$.geojsonId" }
        },
        "UpdateExpression": "SET geojson_stat = :geojson_stat, updateAt = :now",
        "ExpressionAttributeValues": {
          ":geojson_stat": { "M.$": "$.geojson.stat" },
          ":now": { "S.$": "$$.State.EnteredTime" }
        }
      },
      "ResultPath": null,
      "Next": "GeoJSON to MBTiles"
    },
    "Shapefile to GeoJSON": {
      "Type": "Task",
      "Resource": "arn:aws:states:::lambda:invoke",
      "Parameters": {
        "FunctionName": "${convert_shapefile_to_geojson_lambda_name}",
        "Payload": {
          "bucketName.$": "$.shp.bucketName",
          "key.$": "$.shp.key",
          "geojsonId.$": "$.geojsonId"
        }
      },
      "ResultPath": "$.geojson",
      "ResultSelector": {
        "bucketName.$": "$.Payload.bucketName",
        "key.$": "$.Payload.key"
      },
      "Next": "Stat GeoJSON",
      "Catch": [{
        "ErrorEquals": ["States.ALL"],
        "ResultPath": "$.error",
        "Next": "Update GeoJSON Meta (failure)"
      }]
    },
    "CSV to GeoJSON": {
      "Type": "Task",
      "Resource": "arn:aws:states:::lambda:invoke",
      "Parameters": {
        "FunctionName": "${convert_csv_to_geojson_lambda_name}",
        "Payload": {
          "bucketName.$": "$.csv.bucketName",
          "key.$": "$.csv.key",
          "geojsonId.$": "$.geojsonId"
        }
      },
      "ResultPath": "$.geojson",
      "ResultSelector": {
        "bucketName.$": "$.Payload.bucketName",
        "key.$": "$.Payload.key"
      },
      "Next": "Stat GeoJSON",
      "Catch": [{
        "ErrorEquals": ["States.ALL"],
        "ResultPath": "$.error",
        "Next": "Update GeoJSON Meta (failure)"
      }]
    },
    "GeoJSON to MBTiles": {
      "Type": "Task",
      "Resource": "arn:aws:states:::lambda:invoke",
      "Parameters": {
        "FunctionName": "${convert_to_mbtiles_lambda_name}",
        "Payload": {
          "bucketName.$": "$.geojson.bucketName",
          "key.$": "$.geojson.key"
        }
      },
      "ResultPath": "$.mbtiles",
      "ResultSelector": {
        "bucketName.$": "$.Payload.bucketName",
        "key.$": "$.Payload.key"
      },
      "Next": "Deploy MBTiles to EFS",
      "Catch": [{
        "ErrorEquals": ["States.ALL"],
        "ResultPath": "$.error",
        "Next": "Update GeoJSON Meta (failure)"
      }]
    },
    "Deploy MBTiles to EFS": {
      "Type": "Task",
      "Resource": "arn:aws:states:::lambda:invoke",
      "Parameters": {
        "FunctionName": "${deploy_mbtiles_to_efs_lambda_name}",
        "Payload": {
          "sfnExecutionName.$": "$$.Execution.Name",
          "geojsonId.$": "$.geojsonId",
          "bucketName.$": "$.mbtiles.bucketName",
          "key.$": "$.mbtiles.key"
        }
      },
      "ResultSelector": {
        "outputPath.$": "$.Payload.outputPath"
      },
      "ResultPath": "$.deployment",
      "Next": "Update GeoJSON Meta (created)",
      "Catch": [{
        "ErrorEquals": ["States.ALL"],
        "ResultPath": "$.error",
        "Next": "Update GeoJSON Meta (failure)"
      }]
    },
    "Update GeoJSON Meta (created)": {
      "Type": "Task",
      "Resource": "arn:aws:states:::dynamodb:updateItem",
      "Parameters": {
        "TableName": "${geojson_meta_table_name}",
        "Key": {
          "geojsonId": { "S.$": "$.geojsonId" }
        },
        "UpdateExpression": "SET gvp_status = :status, gvp_finish_at = :now, updateAt = :now",
        "ExpressionAttributeValues": {
          ":status": { "S": "created" },
          ":now": { "S.$": "$$.State.EnteredTime" }
        }
      },
      "End": true
    },
    "Update GeoJSON Meta (failure)": {
      "Type": "Task",
      "Resource": "arn:aws:states:::dynamodb:updateItem",
      "Parameters": {
        "TableName": "${geojson_meta_table_name}",
        "Key": {
          "geojsonId": { "S.$": "$.geojsonId" }
        },
        "UpdateExpression": "SET gvp_status = :status, gvp_finish_at = :now, updateAt = :now",
        "ExpressionAttributeValues": {
          ":status": { "S": "failure" },
          ":now": { "S.$": "$$.State.EnteredTime" }
        }
      },
      "Next": "FailState"
    },
    "FailState" : {
      "Type": "Fail"
    }
  }
}
