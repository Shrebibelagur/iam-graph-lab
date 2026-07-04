Import-Module Microsoft.Graph.Authentication -RequiredVersion 2.25.0 -Force
Import-Module Microsoft.Graph.Users -RequiredVersion 2.25.0 -Force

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

Write-Host "=== Entra ID Guest Account Report ===" -ForegroundColor Cyan
Write-Host "Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor Cyan
Write-Host ""

$guestUsers = Get-MgUser -All `
    -Filter "userType eq 'Guest'" `
    -Property DisplayName,UserPrincipalName,AccountEnabled,CreatedDateTime,Mail

$report = foreach ($guest in $guestUsers) {
    [PSCustomObject]@{
        DisplayName  = $guest.DisplayName
        UPN          = $guest.UserPrincipalName
        Email        = $guest.Mail
        Enabled      = $guest.AccountEnabled
        Created      = $guest.CreatedDateTime.ToString("yyyy-MM-dd")
        DaysSinceCreated = (New-TimeSpan -Start $guest.CreatedDateTime -End (Get-Date)).Days
    }
}

if ($report.Count -eq 0) {
    Write-Host "No guest accounts found in tenant" -ForegroundColor Green
} else {
    Write-Host "Total guest accounts: $($report.Count)" -ForegroundColor Yellow
    Write-Host "Enabled: $(($report | Where-Object Enabled -eq $true).Count)" -ForegroundColor Yellow
    Write-Host "Disabled: $(($report | Where-Object Enabled -eq $false).Count)" -ForegroundColor Green
    Write-Host ""
    $report | Sort-Object DaysSinceCreated -Descending | Format-Table -AutoSize

    $outputPath = ".\reports\guest-report-$(Get-Date -Format 'yyyy-MM-dd').csv"
    $report | Export-Csv -Path $outputPath -NoTypeInformation
    Write-Host "Exported to: $outputPath" -ForegroundColor Green
}
