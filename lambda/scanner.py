import json
import boto3
import os

s3 = boto3.client('s3')
sns = boto3.client('sns')
SNS_TOPIC_ARN = os.environ['SNS_TOPIC_ARN']

# 定義副檔名與對應的魔術字節 (Hex 格式)
# JPG/JPEG 的開頭固定是 FF D8 FF
# PNG 的開頭固定是 89 50 4E 47 0D 0A 1A 0A
MAGIC_NUMBERS = {
    "jpg": "FFD8FF",
    "jpeg": "FFD8FF",
    "png": "89504E47"
}

def lambda_handler(event, context):
    for record in event['Records']:
        body = json.loads(record['body'])
        if 'Records' not in body: continue

        for s3_record in body['Records']:
            bucket_name = s3_record['s3']['bucket']['name']
            file_key = s3_record['s3']['object']['key']
            
            # 1. 先拿副檔名
            ext = os.path.splitext(file_key)[1].lower().replace(".", "")
            
            is_suspicious = False
            error_reason = ""

            # 如果副檔名根本不在名單內
            if ext not in MAGIC_NUMBERS:
                is_suspicious = True
                error_reason = f"不支援的副檔名: {ext}"
            else:
                # 2. 方案 A：讀取檔案標頭 (Header) 來驗證內容
                try:
                    # 只抓取前 8 個 bytes 即可辨識
                    response = s3.get_object(Bucket=bucket_name, Key=file_key, Range='bytes=0-7')
                    header_bytes = response['Body'].read()
                    hex_header = header_bytes.hex().upper()
                    
                    # 比對內容是否符合該副檔名的魔術字節
                    expected_magic = MAGIC_NUMBERS[ext]
                    if not hex_header.startswith(expected_magic):
                        is_suspicious = True
                        error_reason = f"檔案內容偽裝！副檔名為 {ext} 但內容特徵碼為 {hex_header[:8]}..."
                except Exception as e:
                    print(f"讀取檔案失敗: {e}")
                    continue

            if is_suspicious:
                print(f"安全攔截: {file_key} | 原因: {error_reason}")
                
                # 發送告警
                sns.publish(
                    TopicArn=SNS_TOPIC_ARN,
                    Subject="S3 內容深度掃描告警",
                    Message=f"偵測到偽裝檔案！\n\n檔案: {file_key}\n原因: {error_reason}\n動作: 檔案已刪除。"
                )
                
                # 刪除檔案
                s3.delete_object(Bucket=bucket_name, Key=file_key)
                
    return {"statusCode": 200}