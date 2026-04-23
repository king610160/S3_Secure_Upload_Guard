# S3 Secure Upload Guard 🛡️

這是一個基於 AWS Serverless 架構的檔案上傳安全檢查自動化專案。當使用者上傳檔案至指定的 S3 Bucket 時，系統會自動驗證檔案的合法性，並針對非法檔案執行即時告警與隔離處置。

---

## 🏗️ 架構圖 (Architectural)

- 黑字為一般的請求流向
- 紅字為發生錯誤時會額外走的流程

    ![系統架構圖](./image/s3_secure_upload.png)

---

## 📌 核心架構與流程

本專案採用非同步事件驅動設計（Event-Driven Architecture），確保系統的高可用性與解耦：

1. **S3 Notification**: 監控檔案上傳事件（`s3:ObjectCreated:*`）。
2. **Amazon SQS**: 作為訊息緩衝與解耦中繼站，接收來自 S3 的通知。
3. **AWS Lambda**: 執行核心邏輯，檢驗檔案副檔名。若判斷為非法副檔名，將執行刪除動作。
4. **Error Handling (DLQ)**: 若 Lambda 執行失敗（如代碼崩潰或權限問題），訊息將自動進入 **Dead Letter Queue** 供後續排查。
5. **Amazon SNS**: 當偵測到非法檔案或處理異常時，發送即時郵件告警給訂閱者。
6. **Amazon CloudWatch**: 記錄所有掃描日誌，提供系統可觀測性（Observability）。

---

## 🚀 功能特點

* **即時自動掃描**：無需人工介入，檔案一經上傳即觸發檢查。
* **強健重試機制**：利用 SQS 內建的 Redrive Policy 與 DLQ 捕獲異常訊息，防止處理遺漏。
* **即時告警系統**：整合 SNS 服務，第一時間透過電子郵件通知資安人員。
* **可觀測性架構**：整合 CloudWatch Logs 與 X-Ray Tracing，追蹤請求流向。
* **基礎設施即代碼 (IaC)**：全資源透過 Terraform 管理，實現環境一鍵部署與銷毀。

---

## 🛠️ 技術棧 (Tech Stack)

* **雲端平台**: AWS (S3, SQS, SNS, Lambda, CloudWatch, IAM)
* **基礎設施管理**: Terraform
* **開發語言**: Python 3.12
* **診斷工具**: AWS X-Ray

---

## 📂 專案結構

```text
.
├── main.tf                # 主程式
├── s3.tf                  # S3 Bucket 與 Notification 設定
├── sqs.tf                 # SQS 設定
├── sns.tf                 # SNS 設定
├── lambda_iam.tf          # Lambda 函數、IAM Role 與 Tracing 設定
├── terraform.tfvars       # 變數定義 (Region, Bucket Name 等)
├── lambda/
│   └── scanner.py         # 檔案檢查核心邏輯 (Python)
└── README.md              # 專案說明文件
```

## 部署與測試

### 1. 執行部署
```bash
terraform init
terraform plan
terraform apply
```

> **注意：** 部署完成後，請務必至您的電子郵件信箱點擊連結，確認 SNS 訂閱通知（Confirm Subscription），否則將無法收到告警。

### 2. 驗證功能
* **合法測試**：上傳 `.jpg` 檔案至 S3，確認檔案存在且 CloudWatch Logs 顯示 `Scan Passed`。
* **非法測試**：上傳 `.exe` 或其他不符規範的檔案，確認 S3 檔案被刪除，並檢查信箱是否收到 SNS 告警郵件。

### 3. 網路連通性診斷 (Optional)
若懷疑網路連線問題，可使用以下工具：

```bash
# 檢查 HTTP 連通性與 S3 端點回應
curl -I https://<your-bucket-name>.s3.amazonaws.com

# 追蹤網路跳數、延遲與丟包率 (需 sudo 權限)
sudo mtr -rw <your-bucket-name>.s3.amazonaws.com
```
---

## 💰 成本優化與 SRE 實踐

* **CloudWatch Logs**: 在 Terraform 中設定 `retention_in_days = 7`，避免測試日誌永久留存產生額外儲存費。
* **SQS 處理**: 搭配 Lambda 併發限制與 DLQ 策略，確保在流量突增時系統依然穩定。
* **自動清理**: S3 Bucket 配置 `force_destroy = true`，確保執行 `terraform destroy` 時能一併清空實驗數據。

---

## ⚖️ 授權 (License)

本專案採用 MIT 授權。