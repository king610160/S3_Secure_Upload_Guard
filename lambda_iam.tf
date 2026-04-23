# 1. 自動打包 Lambda 程式碼
data "archive_file" "lambda_zip" {
  type        = "zip"
  source_dir  = "${path.module}/lambda"
  output_path = "${path.module}/lambda_function.zip"
}

# 2. Lambda 的 IAM Role
resource "aws_iam_role" "lambda_exec_role" {
  name = "s3_scanner_lambda_role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })
}

# 2.5 定義 S3 刪除權限
resource "aws_iam_policy" "lambda_s3_delete" {
  name        = "LambdaS3DeletePolicy"
  description = "Allow Lambda to delete non-compliant objects from S3"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = [
          "s3:DeleteObject",
          "s3:GetObject" # 建議加上 GetObject
        ]
        # 限制只能操作我建立的 Bucket
        Resource = "${aws_s3_bucket.bucket.arn}/*"
      }
    ]
  })
}

# 將 Policy 綁定到 Role
resource "aws_iam_role_policy_attachment" "attach_s3" {
  role       = aws_iam_role.lambda_exec_role.name
  policy_arn = aws_iam_policy.lambda_s3_delete.arn
}

# 3. 賦予權限：CloudWatch Logs + SQS 讀取 + SNS 發送
resource "aws_iam_role_policy_attachment" "lambda_logs" {
  role       = aws_iam_role.lambda_exec_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy_attachment" "lambda_sqs" {
  role       = aws_iam_role.lambda_exec_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaSQSQueueExecutionRole"
}

resource "aws_iam_policy" "lambda_sns_publish" {
  name = "LambdaSNSPublishPolicy"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "sns:Publish"
      Resource = aws_sns_topic.security_alert.arn
    }]
  })
}

resource "aws_iam_role_policy_attachment" "attach_sns" {
  role       = aws_iam_role.lambda_exec_role.name
  policy_arn = aws_iam_policy.lambda_sns_publish.arn
}

# 3.5 賦予權限：X-Ray Tracing
resource "aws_iam_role_policy_attachment" "lambda_xray" {
  role       = aws_iam_role.lambda_exec_role.name
  policy_arn = "arn:aws:iam::aws:policy/AWSXRayDaemonWriteAccess"
}

# 4. 正式建立 Lambda Function
resource "aws_lambda_function" "scanner" {
  filename         = data.archive_file.lambda_zip.output_path
  function_name    = "s3-upload-scanner"
  role             = aws_iam_role.lambda_exec_role.arn
  handler          = "scanner.lambda_handler" # 對應檔案名.函數名
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256
  runtime          = "python3.12"

  environment {
    variables = {
      SNS_TOPIC_ARN = aws_sns_topic.security_alert.arn
    }
  }

  # 啟用 tracing
  tracing_config {
    mode = "Active"
  }
}

# 5. 設定 SQS 觸發 Lambda
resource "aws_lambda_event_source_mapping" "sqs_trigger" {
  event_source_arn = aws_sqs_queue.s3_event_queue.arn
  function_name    = aws_lambda_function.scanner.arn
  batch_size       = 1
}