# AWS Healthcare Claims Serverless Pipeline

This project provisions an event-driven AWS data pipeline for **synthetic healthcare claims CSV files**.

## What it does

1. You upload one or more CSV files to an S3 bucket.
2. S3 emits an object-created event to EventBridge.
3. EventBridge starts an AWS Step Functions workflow.
4. A Python Lambda validates the CSV and registers the job in DynamoDB.
5. Step Functions starts an AWS Glue crawler and waits for it to finish.
6. A second Python Lambda marks the job as `SUCCEEDED` or `FAILED` in DynamoDB.
7. You query the cataloged data with Athena.

## Services used

- S3
- EventBridge
- Lambda (Python 3.12)
- Step Functions
- DynamoDB
- AWS Glue Crawler + Data Catalog
- Athena
- Terraform

## Project structure

```text
aws-healthcare-serverless-pipeline/
├── versions.tf
├── provider.tf
├── variables.tf
├── terraform.tfvars.example
├── main.tf
├── outputs.tf
├── modules/
│   ├── s3/
│   ├── dynamodb/
│   ├── lambda/
│   ├── glue/
│   ├── athena/
│   ├── step_functions/
│   └── eventbridge/
├── lambda_src/
│   ├── validate_claims/main.py
│   └── finalize_job/main.py
├── datasets/
│   ├── claims_jan_2026.csv
│   ├── claims_feb_2026.csv
│   └── claims_mar_2026.csv
└── athena/
    └── sample_queries.sql
```

## Dataset schema

All CSVs use the same schema:

- `claim_id`
- `member_id_masked`
- `provider_type`
- `procedure_code`
- `diagnosis_group`
- `billed_amount`
- `approved_amount`
- `claim_status`
- `service_date`
- `region`

The pipeline is designed for **structured healthcare claims summary CSV files**.

## Before you start

Make sure these work on Ubuntu:

```bash
aws sts get-caller-identity
terraform -version
python3 --version
zip -v
```

## 1) Configure Terraform variables

```bash
cd aws-healthcare-serverless-pipeline
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` if you want a different project prefix.

## 2) Initialize and deploy

```bash
terraform init
terraform fmt -recursive
terraform validate
terraform plan
terraform apply
```

Type `yes` when prompted.

## 3) View outputs

```bash
terraform output
```

Useful outputs:
- raw bucket name
- Athena results bucket
- Glue database name
- Glue table name
- DynamoDB table name
- Step Functions state machine ARN

## 4) Upload sample CSV files

Upload one file first:

```bash
RAW_BUCKET=$(terraform output -raw raw_bucket_name)
aws s3 cp datasets/claims_jan_2026.csv s3://$RAW_BUCKET/raw/claims_jan_2026.csv
```

Then upload more:

```bash
aws s3 cp datasets/claims_feb_2026.csv s3://$RAW_BUCKET/raw/claims_feb_2026.csv
aws s3 cp datasets/claims_mar_2026.csv s3://$RAW_BUCKET/raw/claims_mar_2026.csv
```

Each upload should trigger EventBridge -> Step Functions automatically.

## 5) Watch executions

```bash
STATE_MACHINE_ARN=$(terraform output -raw step_functions_state_machine_arn)
aws stepfunctions list-executions --state-machine-arn "$STATE_MACHINE_ARN" --max-results 10
```

To inspect one execution:

```bash
EXEC_ARN=<paste-execution-arn>
aws stepfunctions describe-execution --execution-arn "$EXEC_ARN"
aws stepfunctions get-execution-history --execution-arn "$EXEC_ARN" --max-items 50
```

## 6) Check job tracking in DynamoDB

```bash
JOBS_TABLE=$(terraform output -raw dynamodb_table_name)
aws dynamodb scan --table-name "$JOBS_TABLE"
```

You should see job records with statuses such as:
- `VALIDATED`
- `SUCCEEDED`
- `FAILED`
- `VALIDATION_FAILED`

## 7) Check that Glue discovered the data

```bash
GLUE_DB=$(terraform output -raw glue_database_name)
aws glue get-tables --database-name "$GLUE_DB"
```

## 8) Run Athena queries

Get outputs:

```bash
ATHENA_WG=$(terraform output -raw athena_workgroup_name)
RESULTS_BUCKET=$(terraform output -raw athena_results_bucket_name)
GLUE_DB=$(terraform output -raw glue_database_name)
GLUE_TABLE=$(terraform output -raw glue_table_name)
```

Quick query example:

```bash
aws athena start-query-execution \
  --work-group "$ATHENA_WG" \
  --query-string "SELECT region, ROUND(SUM(CAST(billed_amount AS DOUBLE)),2) AS total_billed FROM ${GLUE_TABLE} GROUP BY region ORDER BY total_billed DESC;" \
  --query-execution-context Database="$GLUE_DB" \
  --result-configuration OutputLocation=s3://$RESULTS_BUCKET/queries/
```

Then inspect the result:

```bash
QUERY_ID=<paste-query-execution-id>
aws athena get-query-execution --query-execution-id "$QUERY_ID"
aws athena get-query-results --query-execution-id "$QUERY_ID"
```

More sample queries are in `athena/sample_queries.sql`.

## Validation rules

The validation Lambda checks:

- the object exists
- file ends with `.csv`
- file is not empty
- required headers exist

## Cost notes

This project is light, but **Glue and Athena are not fully free-tier**. Keep testing small:

- small CSV files only
- run the crawler only when needed
- avoid repeated Athena queries on large data

## Cleanup

Delete uploaded objects first:

```bash
RAW_BUCKET=$(terraform output -raw raw_bucket_name)
RESULTS_BUCKET=$(terraform output -raw athena_results_bucket_name)
aws s3 rm s3://$RAW_BUCKET --recursive
aws s3 rm s3://$RESULTS_BUCKET --recursive
```

Then destroy infrastructure:

```bash
terraform destroy
```

## Troubleshooting

### Event does not trigger the workflow

Check EventBridge targets and Step Functions executions:

```bash
aws events list-rules --name-prefix healthcare-claims-pipeline
aws events list-targets-by-rule --rule healthcare-claims-pipeline-s3-object-created
aws stepfunctions list-executions --state-machine-arn "$STATE_MACHINE_ARN" --max-results 10
```

### Lambda failed validation

Check CloudWatch logs:

```bash
aws logs describe-log-groups --log-group-name-prefix /aws/lambda/healthcare-claims-pipeline
```

### Glue table not showing up

Make sure your uploaded files are under `raw/` and the crawler finished successfully.
