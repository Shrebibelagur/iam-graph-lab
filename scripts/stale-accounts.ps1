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

Write-Host "=== Stale Account Detection Report ===" -ForegroundColor Cyan
Write-Host "Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor Cyan
Write-Host "Definition: Enabled accounts created more than 30 days ago" -ForegroundColor Cyan
Write-Host ""

$thresholdDate = (Get-Date).AddDays(-30)

$users = Get-MgUser -All -Property `
    DisplayName,
    UserPrincipalName,
    AccountEnabled,
    Department,
    JobTitle,
    UserType,
    CreatedDateTime

$report = foreach ($user in $users) {
    $daysSinceCreation = (New-TimeSpan -Start $user.CreatedDateTime -End (Get-Date)).Days

    $staleRisk = "Low"
    if ($daysSinceCreation -gt 90) {
        $staleRisk = "High"
    } elseif ($daysSinceCreation -gt 30) {
        $staleRisk = "Medium"
    }

    [PSCustomObject]@{
        DisplayName       = $user.DisplayName
        UPN               = $user.UserPrincipalName
        Enabled           = $user.AccountEnabled
        Department        = $user.Department
        UserType          = $user.UserType
        CreatedDate       = $user.CreatedDateTime.ToString("yyyy-MM-dd")
        DaysSinceCreation = $daysSinceCreation
        StaleRisk         = $staleRisk
    }
}

$staleAccounts = $report | Where-Object {
    $_.Enabled -eq $true -and
    $_.DaysSinceCreation -gt 30 -and
    $_.UserType -eq "Member"
}

Write-Host "Total users scanned: $($report.Count)" -ForegroundColor Green
Write-Host "Potentially stale accounts: $($staleAccounts.Count)" -ForegroundColor Yellow
Write-Host "High risk (90+ days): $(($staleAccounts | Where-Object StaleRisk -eq 'High').Count)" -ForegroundColor Red
Write-Host "Medium risk (30-90 days): $(($staleAccounts | Where-Object StaleRisk -eq 'Medium').Count)" -ForegroundColor Yellow
Write-Host ""

Write-Host "=== Potentially Stale Accounts ===" -ForegroundColor Yellow
$staleAccounts | Sort-Object DaysSinceCreation -Descending |
    Format-Table DisplayName, UPN, Department, CreatedDate, DaysSinceCreation, StaleRisk -AutoSize

Write-Host ""
Write-Host "=== Recommended Actions ===" -ForegroundColor Cyan
Write-Host "High risk  â€” review immediately, consider disabling" -ForegroundColor Red
Write-Host "Medium risk â€” flag for manager review" -ForegroundColor Yellow
Write-Host "Note: SignInActivity requires P2 license for accurate last sign-in data" -ForegroundColor Gray

$outputPath = ".\reports\stale-accounts-$(Get-Date -Format 'yyyy-MM-dd').csv"
$report | Export-Csv -Path $outputPath -NoTypeInformation
Write-Host ""
Write-Host "Exported to: $outputPath" -ForegroundColor Green
