resource "aws_iam_role" "sfn_role" {
  name = "${var.project_name}-${var.environment}-sfn-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "states.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })

  tags = var.tags
}

resource "aws_iam_policy" "sfn_policy" {
  name = "${var.project_name}-${var.environment}-sfn-policy"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "lambda:InvokeFunction"
        ]
        Resource = [
          var.validate_lambda_arn,
          var.finalize_lambda_arn
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "glue:StartCrawler",
          "glue:GetCrawler"
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "attach" {
  role       = aws_iam_role.sfn_role.name
  policy_arn = aws_iam_policy.sfn_policy.arn
}

resource "aws_sfn_state_machine" "this" {
  name     = "${var.project_name}-${var.environment}-workflow"
  role_arn = aws_iam_role.sfn_role.arn

  definition = jsonencode({
    Comment = "Healthcare claims pipeline workflow",
    StartAt = "ValidateClaimsFile",
    States = {
      ValidateClaimsFile = {
        Type       = "Task",
        Resource   = "arn:aws:states:::lambda:invoke",
        OutputPath = "$.Payload",
        Parameters = {
          FunctionName = var.validate_lambda_arn
          "Payload.$"  = "$"
        },
        Next = "ValidationDecision"
      },
      ValidationDecision = {
        Type = "Choice",
        Choices = [
          {
            Variable     = "$.validation_status",
            StringEquals = "VALID",
            Next         = "StartGlueCrawler"
          }
        ],
        Default = "MarkValidationFailed"
      },
      StartGlueCrawler = {
        Type     = "Task",
        Resource = "arn:aws:states:::aws-sdk:glue:startCrawler",
        Parameters = {
          Name = var.glue_crawler_name
        },
        ResultPath = "$.glue_start",
        Next       = "WaitForCrawler"
      },
      WaitForCrawler = {
        Type    = "Wait",
        Seconds = 20,
        Next    = "GetCrawlerState"
      },
      GetCrawlerState = {
        Type     = "Task",
        Resource = "arn:aws:states:::aws-sdk:glue:getCrawler",
        Parameters = {
          Name = var.glue_crawler_name
        },
        ResultPath = "$.crawler_status",
        Next       = "CrawlerReady?"
      },
      "CrawlerReady?" = {
        Type = "Choice",
        Choices = [
          {
            Variable     = "$.crawler_status.Crawler.State",
            StringEquals = "READY",
            Next         = "MarkSucceeded"
          }
        ],
        Default = "WaitForCrawler"
      },
      MarkSucceeded = {
        Type       = "Task",
        Resource   = "arn:aws:states:::lambda:invoke",
        OutputPath = "$.Payload",
        Parameters = {
          FunctionName = var.finalize_lambda_arn
          Payload = {
            status     = "SUCCEEDED"
            "job_id.$" = "$.job_id"
            "bucket.$" = "$.bucket"
            "key.$"    = "$.key"
          }
        },
        End = true
      },
      MarkValidationFailed = {
        Type       = "Task",
        Resource   = "arn:aws:states:::lambda:invoke",
        OutputPath = "$.Payload",
        Parameters = {
          FunctionName = var.finalize_lambda_arn
          Payload = {
            status     = "VALIDATION_FAILED"
            reason     = "CSV validation failed"
            "job_id.$" = "$.job_id"
            "bucket.$" = "$.bucket"
            "key.$"    = "$.key"
          }
        },
        End = true
      },
    }
  })

  tags = var.tags
}
