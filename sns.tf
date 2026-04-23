# 定義變數
variable "alert_email" {
  description = "The email address to receive security alerts"
  type        = string
}

# SNS Topic
resource "aws_sns_topic" "security_alert" {
  name = "security-scan-alert"
}

# Email 訂閱 (這部分通常需要手動在 Email 點擊 Confirm)
resource "aws_sns_topic_subscription" "email_target" {
  topic_arn = aws_sns_topic.security_alert.arn
  protocol  = "email"
  endpoint  = var.alert_email # 引用變數
}

# Lambda 觸發設定
resource "aws_lambda_event_source_mapping" "sqs_to_lambda" {
  event_source_arn = aws_sqs_queue.s3_event_queue.arn
  function_name    = aws_lambda_function.scanner.function_name
}