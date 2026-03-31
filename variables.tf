variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-2"
}

variable "project_name" {
  description = "Project prefix used for naming resources"
  type        = string
  default     = "healthcare-claims-pipeline"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "required_csv_headers" {
  description = "Expected CSV headers for claims files"
  type        = list(string)
  default = [
    "claim_id",
    "member_id_masked",
    "provider_type",
    "procedure_code",
    "diagnosis_group",
    "billed_amount",
    "approved_amount",
    "claim_status",
    "service_date",
    "region"
  ]
}

variable "tags" {
  description = "Common tags"
  type        = map(string)
  default = {
    Project     = "healthcare-claims-pipeline"
    Environment = "dev"
    ManagedBy   = "terraform"
  }
}
