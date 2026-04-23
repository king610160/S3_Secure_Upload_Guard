# 建立隨機 ID
resource "random_id" "id" {
  byte_length = 6
}

resource "aws_s3_bucket" "bucket" {
  bucket = "picture-bucket-${random_id.id.hex}"
  force_destroy = true
}

# 所有檔案都往 SQS 推
resource "aws_s3_bucket_notification" "bucket_notification" {
  bucket = aws_s3_bucket.bucket.id

  queue {
    queue_arn     = aws_sqs_queue.s3_event_queue.arn
    events        = ["s3:ObjectCreated:*"]
  }

  depends_on = [aws_sqs_queue_policy.allow_s3_to_sqs]
}

# # 動態建立 bucket notification，原本只針對幾個副檔名偵測
# resource "aws_s3_bucket_notification" "bucket_notification" {
#   bucket = aws_s3_bucket.bucket.id

#   # 針對圖片建通知
#   dynamic "queue" {
#     for_each = [".jpg", ".jpeg", ".png"]
#     content {
#       queue_arn     = aws_sqs_queue.s3_event_queue.arn
#       events        = ["s3:ObjectCreated:*"]
#       filter_suffix = queue.value
#     }
#   }

#   depends_on = [aws_sqs_queue_policy.allow_s3_to_sqs]
# }

# # 原本限制只有某些副檔名檔案可以上傳
# resource "aws_s3_bucket_policy" "allow_only_images" {
#   bucket = aws_s3_bucket.bucket.id
#   policy = jsonencode({
#     Version = "2012-10-17"
#     Statement = [
#       {
#         Sid       = "DenyNonImageUploads"
#         Effect    = "Deny"
#         Principal = "*"
#         Action    = "s3:PutObject"
#         # 這裡鎖定整個 bucket 的路徑
#         Resource  = "${aws_s3_bucket.bucket.arn}/*"
#         Condition = {
#           # 關鍵修正：使用 arn 匹配來檢查檔名後綴
#           ArnNotLike = {
#             # 以前的寫法
#             # "aws:SourceArn": [
#             #   "${aws_s3_bucket.bucket.arn}/*.jpg",
#             #   "${aws_s3_bucket.bucket.arn}/*.jpeg",
#             #   "${aws_s3_bucket.bucket.arn}/*.png"
#             # ]
#             "aws:ResourceArn": [
#               "arn:aws:s3:::${aws_s3_bucket.bucket.id}/*.jpg",
#               "arn:aws:s3:::${aws_s3_bucket.bucket.id}/*.jpeg",
#               "arn:aws:s3:::${aws_s3_bucket.bucket.id}/*.png"
#             ]
#           }
#         }
#       }
#     ]
#   })
# }