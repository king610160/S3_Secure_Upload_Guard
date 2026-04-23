# Dead Letter Queue
resource "aws_sqs_queue" "s3_event_dlq" {
  name = "s3-upload-dlq"
}

# Main Queue
resource "aws_sqs_queue" "s3_event_queue" {
  name                      = "s3-upload-queue"
  receive_wait_time_seconds = 10
  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.s3_event_dlq.arn
    maxReceiveCount     = 3
  })
}

# SQS Policy: 允許 S3 Bucket 傳送訊息
resource "aws_sqs_queue_policy" "allow_s3_to_sqs" {
  queue_url = aws_sqs_queue.s3_event_queue.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "s3.amazonaws.com" }
      Action    = "sqs:SendMessage"
      Resource  = aws_sqs_queue.s3_event_queue.arn
      Condition = {
        ArnLike = { "aws:SourceArn": aws_s3_bucket.bucket.arn }
      }
    }]
  })
}