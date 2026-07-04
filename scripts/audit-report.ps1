Import-Module Microsoft.Graph.Authentication -RequiredVersion 2.25.0 -Force
Import-Module Microsoft.Graph.Reports -RequiredVersion 2.25.0 -Force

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

Write-Host "=== Entra ID Audit Report ===" -ForegroundColor Cyan
Write-Host "Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor Cyan
Write-Host ""

$since = (Get-Date).AddDays(-7).ToString("yyyy-MM-ddTHH:mm:ssZ")

$logs = Get-MgAuditLogDirectoryAudit `
    -Filter "activityDateTime ge $since" `
    -All

$report = foreach ($log in $logs) {
    $initiatedBy = ""
    if ($log.InitiatedBy.App.DisplayName) {
        $initiatedBy = $log.InitiatedBy.App.DisplayName
    } elseif ($log.InitiatedBy.User.UserPrincipalName) {
        $initiatedBy = $log.InitiatedBy.User.UserPrincipalName
    }

    $target = ($log.TargetResources | Select-Object -First 1).DisplayName

    [PSCustomObject]@{
        DateTime    = $log.ActivityDateTime.ToString("yyyy-MM-dd HH:mm:ss")
        Operation   = $log.ActivityDisplayName
        Result      = $log.Result
        InitiatedBy = $initiatedBy
        Target      = $target
    }
}

Write-Host "Total operations (last 7 days): $($report.Count)" -ForegroundColor Green
Write-Host ""

Write-Host "=== Operations Summary ===" -ForegroundColor Cyan
$report | Group-Object Operation | Sort-Object Count -Descending |
    Format-Table Name, Count -AutoSize

Write-Host ""
Write-Host "=== Full Audit Log ===" -ForegroundColor Cyan
$report | Sort-Object DateTime -Descending | Format-Table -AutoSize

$outputPath = ".\reports\audit-report-$(Get-Date -Format 'yyyy-MM-dd').csv"
$report | Export-Csv -Path $outputPath -NoTypeInformation
Write-Host "Exported to: $outputPath" -ForegroundColor Green
