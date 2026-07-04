Import-Module Microsoft.Graph.Authentication -RequiredVersion 2.25.0 -Force
Import-Module Microsoft.Graph.Applications -RequiredVersion 2.25.0 -Force

$config = Get-Content C:\iam-jml-lab\config\secrets.json | ConvertFrom-Json

$body = @{
    Grant_Type    = "client_credentials"
    Scope         = "https://graph.microsoft.com/.default"
    Client_Id     = $config.ClientId
    Client_Secret = $config.ClientSecret
}

$token = Invoke-RestMethod `
    -Uri "https://login.microsoftonline.com/$($config.TenantId)/oauth2/v2.0/token" `
    -Method POST `
    -Body $body

Connect-MgGraph -AccessToken ($token.access_token | ConvertTo-SecureString -AsPlainText -Force)

Write-Host "=== App Registration Secret Expiry Report ===" -ForegroundColor Cyan
Write-Host "Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor Cyan
Write-Host "Checking for secrets expiring within 30 days..." -ForegroundColor Cyan
Write-Host ""

$apps = Get-MgApplication -All -Property DisplayName,AppId,PasswordCredentials

$report = foreach ($app in $apps) {
    foreach ($secret in $app.PasswordCredentials) {
        $daysUntilExpiry = (New-TimeSpan -Start (Get-Date) -End $secret.EndDateTime).Days

        $status = "OK"
        if ($daysUntilExpiry -lt 0) {
            $status = "EXPIRED"
        } elseif ($daysUntilExpiry -le 30) {
            $status = "EXPIRING SOON"
        }

        [PSCustomObject]@{
            AppName         = $app.DisplayName
            AppId           = $app.AppId
            SecretName      = $secret.DisplayName
            ExpiryDate      = $secret.EndDateTime.ToString("yyyy-MM-dd")
            DaysUntilExpiry = $daysUntilExpiry
            Status          = $status
        }
    }
}

$expired = $report | Where-Object Status -eq "EXPIRED"
$expiringSoon = $report | Where-Object Status -eq "EXPIRING SOON"
$healthy = $report | Where-Object Status -eq "OK"

Write-Host "Total secrets: $($report.Count)" -ForegroundColor Green
Write-Host "Expired: $($expired.Count)" -ForegroundColor Red
Write-Host "Expiring within 30 days: $($expiringSoon.Count)" -ForegroundColor Yellow
Write-Host "Healthy: $($healthy.Count)" -ForegroundColor Green
Write-Host ""

if ($expired.Count -gt 0) {
    Write-Host "=== EXPIRED SECRETS ===" -ForegroundColor Red
    $expired | Format-Table AppName, SecretName, ExpiryDate, DaysUntilExpiry -AutoSize
}

if ($expiringSoon.Count -gt 0) {
    Write-Host "=== EXPIRING SOON ===" -ForegroundColor Yellow
    $expiringSoon | Sort-Object DaysUntilExpiry | Format-Table AppName, SecretName, ExpiryDate, DaysUntilExpiry -AutoSize
}

Write-Host "=== ALL SECRETS ===" -ForegroundColor Cyan
$report | Sort-Object DaysUntilExpiry | Format-Table AppName, SecretName, ExpiryDate, DaysUntilExpiry, Status -AutoSize

$outputPath = ".\reports\expiring-secrets-$(Get-Date -Format 'yyyy-MM-dd').csv"
$report | Export-Csv -Path $outputPath -NoTypeInformation
Write-Host "Exported to: $outputPath" -ForegroundColor Green
