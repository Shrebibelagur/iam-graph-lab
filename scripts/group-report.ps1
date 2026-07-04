Import-Module Microsoft.Graph.Authentication -RequiredVersion 2.25.0 -Force
Import-Module Microsoft.Graph.Users -RequiredVersion 2.25.0 -Force
Import-Module Microsoft.Graph.Groups -RequiredVersion 2.25.0 -Force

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

Write-Host "=== Entra ID Group Report ===" -ForegroundColor Cyan
Write-Host "Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor Cyan
Write-Host ""

$groups = Get-MgGroup -All -Property `
    DisplayName,
    Description,
    SecurityEnabled,
    MailEnabled,
    GroupTypes,
    CreatedDateTime

$report = foreach ($group in $groups) {
    $members = Get-MgGroupMember -GroupId $group.Id -All
    $memberCount = $members.Count

    $groupType = "Security"
    if ($group.MailEnabled -and $group.SecurityEnabled) {
        $groupType = "Mail-enabled Security"
    } elseif ($group.MailEnabled) {
        $groupType = "Distribution"
    } elseif ($group.GroupTypes -contains "Unified") {
        $groupType = "Microsoft 365"
    }

    [PSCustomObject]@{
        DisplayName  = $group.DisplayName
        Type         = $groupType
        MemberCount  = $memberCount
        Empty        = ($memberCount -eq 0)
        Created      = $group.CreatedDateTime.ToString("yyyy-MM-dd")
        Description  = $group.Description
    }
}

Write-Host "Total groups: $($report.Count)" -ForegroundColor Green
Write-Host "Empty groups: $(($report | Where-Object Empty -eq $true).Count)" -ForegroundColor Red
Write-Host "Security groups: $(($report | Where-Object Type -eq 'Security').Count)" -ForegroundColor Green
Write-Host ""

$report | Sort-Object MemberCount | Format-Table DisplayName, Type, MemberCount, Empty, Created -AutoSize

Write-Host ""
Write-Host "=== Empty Groups ===" -ForegroundColor Red
$report | Where-Object Empty -eq $true | Format-Table DisplayName, Type, Created -AutoSize

$outputPath = ".\reports\group-report-$(Get-Date -Format 'yyyy-MM-dd').csv"
$report | Export-Csv -Path $outputPath -NoTypeInformation
Write-Host "Exported to: $outputPath" -ForegroundColor Green
