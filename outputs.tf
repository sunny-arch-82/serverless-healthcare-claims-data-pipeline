output "raw_bucket_name" {
  value = module.s3.raw_bucket_name
}

output "raw_bucket_arn" {
  value = module.s3.raw_bucket_arn
}

output "athena_results_bucket_name" {
  value = module.s3.athena_results_bucket_name
}

output "dynamodb_table_name" {
  value = module.dynamodb.table_name
}

output "glue_database_name" {
  value = module.glue.database_name
}

output "glue_table_name" {
  value = module.glue.table_name
}

output "athena_workgroup_name" {
  value = module.athena.workgroup_name
}

output "step_functions_state_machine_arn" {
  value = module.step_functions.state_machine_arn
}
