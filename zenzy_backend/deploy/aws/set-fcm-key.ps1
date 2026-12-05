<#
.SYNOPSIS
  Lưu khoá service account Firebase vào SSM (/zenzy/prod/FCM_SERVICE_ACCOUNT_BASE64) để server gửi thông báo đẩy
  qua FCM, rồi xoá file khoá khỏi máy.

.DESCRIPTION
  Lấy file khoá: Firebase console → Project settings → Service accounts → Generate new private key.
  Script kiểm tra file là khoá service account (có project_id, client_email, private_key), mã hoá base64 và lưu
  dạng SecureString. Nội dung khoá không được in ra. Sau đó chạy deploy.ps1 để server nạp khoá.

    powershell -ExecutionPolicy Bypass -File zenzy_backend\deploy\aws\set-fcm-key.ps1 -Path "C:\Users\...\zenzy-xxxx-firebase-adminsdk-xxxx.json"
    powershell -ExecutionPolicy Bypass -File zenzy_backend\deploy\aws\set-fcm-key.ps1 -Path ... -KeepFile   # không xoá file
#>
param(
  [Parameter(Mandatory = $true)][string]$Path,
  [string]$Region = 'ap-southeast-1',
  [switch]$KeepFile
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path $Path)) { throw "File not found: $Path" }
$json = Get-Content -Raw $Path | ConvertFrom-Json
if ($json.type -ne 'service_account' -or -not $json.project_id -or -not $json.client_email -or -not $json.private_key) {
  throw 'This is not a Firebase service-account key (expected type service_account with project_id, client_email, private_key)'
}
$b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Resolve-Path $Path)))
aws ssm put-parameter --region $Region --name /zenzy/prod/FCM_SERVICE_ACCOUNT_BASE64 --type SecureString --value $b64 --overwrite | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Could not save FCM_SERVICE_ACCOUNT_BASE64 in SSM' }
Write-Host "Saved the key of $($json.client_email) (project $($json.project_id)) in SSM."
if (-not $KeepFile) {
  Remove-Item $Path
  Write-Host "Deleted $Path"
}
Write-Host 'Next: deploy.ps1 so the API loads it.'
