<#
.SYNOPSIS
  Bật (hoặc tắt) lọc nội dung bằng AI trên server, rồi nạp danh sách từ cần duyệt vào MongoDB.

.DESCRIPTION
  Chạy SAU deploy.ps1 (image mới đã có sẵn mô hình ViSoBERT ở /app/models/vn-toxicity, khoảng 100 MB).
  Script này:
    1. ghi /zenzy/prod/MODERATION_AI và /zenzy/prod/MODERATION_MODEL_DIR vào SSM Parameter Store
    2. chạy update.sh trên EC2 (nạp lại biến từ SSM, khởi động lại API)
    3. chạy db-init trong container API: cập nhật validator và thêm các từ cần duyệt
       (src/core/watch-words.ts) vào banned_keywords, không ghi đè từ đã có
    4. in RAM còn trống của máy và của từng container

    powershell -ExecutionPolicy Bypass -File zenzy_backend\deploy\aws\enable-ai.ps1
    powershell -ExecutionPolicy Bypass -File zenzy_backend\deploy\aws\enable-ai.ps1 -Mode off
#>
param(
  [ValidateSet('onnx', 'off')][string]$Mode = 'onnx',
  [string]$Region = 'ap-southeast-1',
  [string]$StackName = 'zenzy'
)
$ErrorActionPreference = 'Stop'

$instance = aws cloudformation describe-stacks --region $Region --stack-name $StackName `
  --query "Stacks[0].Outputs[?OutputKey=='InstanceId'].OutputValue" --output text
if ($LASTEXITCODE -ne 0 -or -not $instance -or $instance -eq 'None') { throw "Stack '$StackName' not found in $Region" }
$instance = $instance.Trim()

Write-Host "==> MODERATION_AI=$Mode in SSM"
aws ssm put-parameter --region $Region --name /zenzy/prod/MODERATION_AI --type String --value $Mode --overwrite | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Could not save MODERATION_AI in SSM' }
aws ssm put-parameter --region $Region --name /zenzy/prod/MODERATION_MODEL_DIR --type String --value /app/models/vn-toxicity --overwrite | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Could not save MODERATION_MODEL_DIR in SSM' }

Write-Host "==> Reloading the API on $instance and adding the watch words"
$params = Join-Path ([IO.Path]::GetTempPath()) 'zenzy-ai-ssm.json'
$commands = @(
  'cd /opt/zenzy',
  './update.sh',
  'sleep 15',
  'docker compose --env-file stack.env exec -T api node dist/scripts/db-init.js',
  'docker compose --env-file stack.env logs --tail 200 api | grep -E "ContentClassifier|AI screening" || true',
  'free -m',
  'docker stats --no-stream --format "{{.Name}} {{.MemUsage}}"'
)
[IO.File]::WriteAllText($params, (@{ commands = $commands } | ConvertTo-Json), (New-Object Text.UTF8Encoding $false))
$cmdId = aws ssm send-command --region $Region --instance-ids $instance --document-name AWS-RunShellScript `
  --comment "zenzy ai $Mode" --parameters "file://$params" --query 'Command.CommandId' --output text
Remove-Item $params
if ($LASTEXITCODE -ne 0) { throw 'send-command failed' }
do {
  Start-Sleep -Seconds 3
  $status = aws ssm get-command-invocation --region $Region --command-id $cmdId --instance-id $instance --query 'Status' --output text 2>$null
} while ($status -in @('Pending', 'InProgress', 'Delayed', ''))
aws ssm get-command-invocation --region $Region --command-id $cmdId --instance-id $instance `
  --query '[StandardOutputContent,StandardErrorContent]' --output text
if ($status -ne 'Success') { throw "AI setup finished with status $status" }
Write-Host "AI screening: $Mode"
