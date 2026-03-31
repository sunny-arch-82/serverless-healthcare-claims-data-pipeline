variable "project_name" { type = string }
variable "environment" { type = string }
variable "validate_lambda_arn" { type = string }
variable "finalize_lambda_arn" { type = string }
variable "glue_crawler_name" { type = string }
variable "tags" { type = map(string) }
