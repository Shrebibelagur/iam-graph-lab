@'
# IAM Microsoft Graph API Deep Dive Lab

## Overview
A suite of PowerShell scripts using Microsoft Graph API to report
on and govern a Microsoft Entra ID tenant. Covers user reporting,
group analysis, stale account detection, secret expiry monitoring,
guest account auditing, and audit log export.

## Scripts

| Script | What it does |
|---|---|
| user-report.ps1 | All users with sign-in status and department |
| group-report.ps1 | All groups with member count and empty group detection |
| stale-accounts.ps1 | Users with no sign-in for 30+ days |
| expiring-secrets.ps1 | App registrations with secrets expiring soon |
| guest-accounts.ps1 | All external/guest users in the tenant |
| audit-report.ps1 | Last 7 days of identity operations |

## Prerequisites
- Microsoft Entra ID tenant
- PowerShell 7+
- Microsoft.Graph module v2.25.0
- App registration with correct permissions

## Key learnings
(updated as the project progresses)
'@ | Set-Content -Path README.md -Encoding UTF8