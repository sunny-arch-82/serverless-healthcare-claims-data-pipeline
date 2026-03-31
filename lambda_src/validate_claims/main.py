import csv
import io
import json
import os
import uuid
from datetime import datetime, timezone
from urllib.parse import unquote_plus

import boto3
from botocore.exceptions import ClientError

s3 = boto3.client("s3")
dynamodb = boto3.resource("dynamodb")

JOBS_TABLE = os.environ["JOBS_TABLE"]
REQUIRED_COLUMNS = [c.strip() for c in os.environ["REQUIRED_COLUMNS"].split(",") if c.strip()]

table = dynamodb.Table(JOBS_TABLE)


def _normalize_event(event: dict) -> tuple[str, str]:
    if "bucket" in event and "key" in event:
        return event["bucket"], unquote_plus(event["key"])

    if "detail" in event:
        bucket = event["detail"]["bucket"]["name"]
        key = unquote_plus(event["detail"]["object"]["key"])
        return bucket, key

    raise ValueError("Unsupported event format")


def _update_job(job_id: str, bucket: str, key: str, status: str, reason: str | None = None):
    item = {
        "job_id": job_id,
        "bucket": bucket,
        "object_key": key,
        "status": status,
        "updated_at": datetime.now(timezone.utc).isoformat()
    }
    if reason:
        item["reason"] = reason
    table.put_item(Item=item)


def handler(event, context):
    print("Received event:", json.dumps(event))
    bucket, key = _normalize_event(event)
    job_id = str(uuid.uuid4())

    if not key.lower().endswith(".csv"):
        _update_job(job_id, bucket, key, "VALIDATION_FAILED", "Only CSV files are accepted")
        return {
            "job_id": job_id,
            "bucket": bucket,
            "key": key,
            "validation_status": "INVALID",
            "reason": "Only CSV files are accepted"
        }

    try:
        obj = s3.get_object(Bucket=bucket, Key=key)
        raw = obj["Body"].read().decode("utf-8")
    except ClientError as exc:
        _update_job(job_id, bucket, key, "FAILED", f"Unable to read file: {str(exc)}")
        raise

    if not raw.strip():
        _update_job(job_id, bucket, key, "VALIDATION_FAILED", "CSV file is empty")
        return {
            "job_id": job_id,
            "bucket": bucket,
            "key": key,
            "validation_status": "INVALID",
            "reason": "CSV file is empty"
        }

    reader = csv.reader(io.StringIO(raw))
    headers = next(reader, None)
    if not headers:
        _update_job(job_id, bucket, key, "VALIDATION_FAILED", "CSV header row not found")
        return {
            "job_id": job_id,
            "bucket": bucket,
            "key": key,
            "validation_status": "INVALID",
            "reason": "CSV header row not found"
        }

    missing = [col for col in REQUIRED_COLUMNS if col not in headers]
    if missing:
        reason = f"Missing required columns: {', '.join(missing)}"
        _update_job(job_id, bucket, key, "VALIDATION_FAILED", reason)
        return {
            "job_id": job_id,
            "bucket": bucket,
            "key": key,
            "validation_status": "INVALID",
            "reason": reason
        }

    _update_job(job_id, bucket, key, "VALIDATED")
    return {
        "job_id": job_id,
        "bucket": bucket,
        "key": key,
        "validation_status": "VALID",
        "record_hint": max(raw.count("\n") - 1, 0)
    }
