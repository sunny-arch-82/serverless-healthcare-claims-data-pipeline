locals {
  common_name = "${var.project_name}-${var.environment}"
}

resource "random_id" "suffix" {
  byte_length = 3
}

module "s3" {
  source = "./modules/s3"

  project_name  = var.project_name
  environment   = var.environment
  random_suffix = random_id.suffix.hex
  tags          = var.tags
}

module "dynamodb" {
  source = "./modules/dynamodb"

  table_name = "${local.common_name}-jobs"
  tags       = var.tags
}

module "lambda_validate" {
  source = "./modules/lambda"

  function_name = "${local.common_name}-validate-claims"
  source_dir    = "${path.root}/lambda_src/validate_claims"
  handler       = "main.handler"
  runtime       = "python3.12"
  timeout       = 30
  memory_size   = 256
  environment_variables = {
    JOBS_TABLE       = module.dynamodb.table_name
    REQUIRED_COLUMNS = join(",", var.required_csv_headers)
  }
  policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:HeadObject"
        ]
        Resource = [
          "${module.s3.raw_bucket_arn}/*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "dynamodb:PutItem",
          "dynamodb:UpdateItem"
        ]
        Resource = module.dynamodb.table_arn
      }
    ]
  })
  tags = var.tags
}

module "lambda_finalize" {
  source = "./modules/lambda"

  function_name = "${local.common_name}-finalize-job"
  source_dir    = "${path.root}/lambda_src/finalize_job"
  handler       = "main.handler"
  runtime       = "python3.12"
  timeout       = 30
  memory_size   = 256
  environment_variables = {
    JOBS_TABLE = module.dynamodb.table_name
  }
  policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "dynamodb:UpdateItem",
          "dynamodb:GetItem"
        ]
        Resource = module.dynamodb.table_arn
      }
    ]
  })
  tags = var.tags
}

module "glue" {
  source = "./modules/glue"

  project_name    = var.project_name
  environment     = var.environment
  raw_bucket_name = module.s3.raw_bucket_name
  raw_data_prefix = "raw/"
  tags            = var.tags
}

module "athena" {
  source = "./modules/athena"

  project_name        = var.project_name
  environment         = var.environment
  results_bucket_name = module.s3.athena_results_bucket_name
  tags                = var.tags
}

module "step_functions" {
  source = "./modules/step_functions"

  project_name        = var.project_name
  environment         = var.environment
  validate_lambda_arn = module.lambda_validate.lambda_arn
  finalize_lambda_arn = module.lambda_finalize.lambda_arn
  glue_crawler_name   = module.glue.crawler_name
  tags                = var.tags
}

module "eventbridge" {
  source = "./modules/eventbridge"

  project_name      = var.project_name
  environment       = var.environment
  raw_bucket_name   = module.s3.raw_bucket_name
  state_machine_arn = module.step_functions.state_machine_arn
  tags              = var.tags
}
