import json
import os
from datetime import datetime, timezone

import boto3

JOBS_TABLE = os.environ["JOBS_TABLE"]
dynamodb = boto3.resource("dynamodb")
table = dynamodb.Table(JOBS_TABLE)


def handler(event, context):
    print("Finalize event:", json.dumps(event))

    job_id = event["job_id"]
    status = event.get("status", "SUCCEEDED")
    reason = event.get("reason", "")

    expression = "SET #s = :s, updated_at = :u"
    names = {"#s": "status"}
    values = {
        ":s": status,
        ":u": datetime.now(timezone.utc).isoformat()
    }

    if reason:
        expression += ", reason = :r"
        values[":r"] = reason

    table.update_item(
        Key={"job_id": job_id},
        UpdateExpression=expression,
        ExpressionAttributeNames=names,
        ExpressionAttributeValues=values,
    )

    return {
        "job_id": job_id,
        "status": status,
        "reason": reason,
        "message": "Job status updated"
    }
