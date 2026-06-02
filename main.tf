provider "aws" {
  region = "ap-northeast-1"

  default_tags {
    tags = {
      Env     = terraform.workspace
      Project = "geojson-vector-pipeline"
    }
  }
}

provider "aws" {
  alias  = "us-east-1"
  region = "us-east-1"

  default_tags {
    tags = {
      Env     = terraform.workspace
      Project = "geojson-vector-pipeline"
    }
  }
}

terraform {
  backend "s3" {
    bucket         = "gl-tfstate-tokyo"
    region         = "ap-northeast-1"
    key            = "geojson-vector-pipeline.tfstate"
    encrypt        = true
    dynamodb_table = "tfstate-lock"
  }

  required_version = ">= 0.14"

  required_providers {
    aws = {
      "source"  = "hashicorp/aws"
      "version" = "~> 3.28"
    }
  }
}

data "terraform_remote_state" "infrastructure" {
  backend = "s3"

  config = {
    bucket         = "gl-tfstate-tokyo"
    region         = "ap-northeast-1"
    key            = "infrastructure.tfstate"
    encrypt        = true
    dynamodb_table = "tfstate-lock"
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
