Import-Module Microsoft.Graph.Authentication -RequiredVersion 2.25.0 -Force
Import-Module Microsoft.Graph.Users -RequiredVersion 2.25.0 -Force
Import-Module Microsoft.Graph.Identity.DirectoryManagement -RequiredVersion 2.25.0 -Force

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

Write-Host "=== Entra ID User Report ===" -ForegroundColor Cyan
Write-Host "Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor Cyan
Write-Host ""

$users = Get-MgUser -All -Property `
    DisplayName,
    UserPrincipalName,
    AccountEnabled,
    Department,
    JobTitle,
    UserType,
    CreatedDateTime

$report = foreach ($user in $users) {
    [PSCustomObject]@{
        DisplayName  = $user.DisplayName
        UPN          = $user.UserPrincipalName
        Enabled      = $user.AccountEnabled
        Department   = $user.Department
        JobTitle     = $user.JobTitle
        UserType     = $user.UserType
        Created      = $user.CreatedDateTime.ToString("yyyy-MM-dd")
    }
}

Write-Host "Total users: $($report.Count)" -ForegroundColor Green
Write-Host "Enabled: $(($report | Where-Object Enabled -eq $true).Count)" -ForegroundColor Green
Write-Host "Disabled: $(($report | Where-Object Enabled -eq $false).Count)" -ForegroundColor Yellow
Write-Host "Guest users: $(($report | Where-Object UserType -eq 'Guest').Count)" -ForegroundColor Yellow
Write-Host ""

$report | Format-Table -AutoSize

$outputPath = ".\reports\user-report-$(Get-Date -Format 'yyyy-MM-dd').csv"
$report | Export-Csv -Path $outputPath -NoTypeInformation
Write-Host "Exported to: $outputPath" -ForegroundColor Green
