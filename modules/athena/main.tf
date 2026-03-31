resource "aws_athena_workgroup" "this" {
  name = "${var.project_name}-${var.environment}-wg"

  configuration {
    enforce_workgroup_configuration    = true
    publish_cloudwatch_metrics_enabled = true

    result_configuration {
      output_location = "s3://${var.results_bucket_name}/queries/"
    }
  }

  tags = var.tags
}
