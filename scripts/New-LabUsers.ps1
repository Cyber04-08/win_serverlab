<#
.SYNOPSIS
Creates Active Directory users from a CSV file.

.DESCRIPTION
Each CSV row needs FirstName, LastName, Department and Title.

The script works in two passes:
  1. Validate every row first. A row is valid only if its Department matches exactly
     one OU name and a <Department>_GG group exists. If any row is bad, the script
     stops and creates nothing, so a typo can't leave a half-imported file.
  2. Create the users. The username is first initial + last name, lowercase
     (Maya Brooks -> mbrooks). Accounts that already exist are skipped. New accounts go
     in their department OU, must change their password at first logon, and are added
     to their department group.

.PARAMETER Path
CSV file to read. Defaults to users.csv in the same folder as this script.

.EXAMPLE
.\New-LabUsers.ps1 -WhatIf
Preview what would happen. Nothing changes.

.EXAMPLE
.\New-LabUsers.ps1 -Path .\test.csv
Create the users in test.csv. Prompts once for a temporary password.

.NOTES
Run in an elevated PowerShell 5.1 session on DC01 as a Domain Admin.
Needs the ActiveDirectory module.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$Path
)

# Default to users.csv next to this script (falls back to the current folder)
if (-not $Path) {
    $here = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
    $Path = Join-Path $here 'users.csv'
}

Import-Module ActiveDirectory
$ErrorActionPreference = 'Stop'

$upnSuffix = (Get-ADDomain).DNSRoot
$required  = 'FirstName', 'LastName', 'Department', 'Title'

# --- Read the CSV and check its shape --------------------------------------
if (-not (Test-Path $Path)) { throw "CSV not found: $Path" }

$rows = @(Import-Csv -Path $Path)
if ($rows.Count -eq 0) { throw "CSV has no rows: $Path" }

$missingColumns = $required | Where-Object { $rows[0].PSObject.Properties.Name -notcontains $_ }
if ($missingColumns) { throw "CSV is missing column(s): $($missingColumns -join ', ')" }

# --- Pass 1: validate every row, create nothing ------------------------------
$problems  = @()
$plan      = @()
$seen      = @{}
$rowNumber = 1    # row 1 is the header, so the first data row is row 2

foreach ($row in $rows) {
    $rowNumber++

    $first = "$($row.FirstName)".Trim()
    $last  = "$($row.LastName)".Trim()
    $dept  = "$($row.Department)".Trim()

    if (-not $first -or -not $last -or -not $dept) {
        $problems += "Row ${rowNumber}: FirstName, LastName and Department can't be blank"
        continue
    }

    # Username: first initial + last name, lowercase, letters and digits only
    $sam = $first.Substring(0, 1).ToLower() + ($last.ToLower() -replace '[^a-z0-9]', '')

    if ($sam.Length -gt 20) {
        $problems += "Row ${rowNumber}: username $sam is longer than 20 characters"
        continue
    }
    if ($seen.ContainsKey($sam)) {
        $problems += "Row ${rowNumber}: username $sam is already used by row $($seen[$sam])"
        continue
    }
    $seen[$sam] = $rowNumber

    $group = "${dept}_GG"
    $ou    = @(Get-ADOrganizationalUnit -Filter "Name -eq '$dept'")
    $grp   = Get-ADGroup -Filter "Name -eq '$group'"

    $rowOk = $true
    if ($ou.Count -eq 0) { $problems += "Row ${rowNumber}: no OU named $dept"; $rowOk = $false }
    if ($ou.Count -gt 1) { $problems += "Row ${rowNumber}: more than one OU named $dept"; $rowOk = $false }
    if (-not $grp)       { $problems += "Row ${rowNumber}: group $group not found"; $rowOk = $false }

    if ($rowOk) {
        $plan += [pscustomobject]@{
            Row   = $rowNumber
            First = $first
            Last  = $last
            Dept  = $dept
            Title = "$($row.Title)".Trim()
            Sam   = $sam
            Group = $group
            OU    = $ou[0].DistinguishedName
        }
    }
}

if ($problems.Count -gt 0) {
    $problems | ForEach-Object { Write-Warning $_ }
    throw "Fix the CSV first. Nothing was created."
}

Write-Host "All $($plan.Count) rows valid."

# --- Pass 2: create the users -------------------------------------------------
$created  = 0
$skipped  = 0
$failed   = 0
$password = $null

foreach ($item in $plan) {
    if (Get-ADUser -Filter "SamAccountName -eq '$($item.Sam)'") {
        Write-Host "$($item.Sam): Account Already Exists"
        $skipped++
        continue
    }

    $action = "Create in $($item.OU) and add to $($item.Group)"
    if (-not $PSCmdlet.ShouldProcess($item.Sam, $action)) { continue }

    $userCreated = $false
    try {
        # Ask for the temporary password once, and only when something needs creating
        if (-not $password) {
            $password = Read-Host "Temporary password for new users" -AsSecureString
        }

        $params = @{
            Name                  = "$($item.First) $($item.Last)"
            GivenName             = $item.First
            Surname               = $item.Last
            DisplayName           = "$($item.First) $($item.Last)"
            SamAccountName        = $item.Sam
            UserPrincipalName     = "$($item.Sam)@$upnSuffix"
            Path                  = $item.OU
            Department            = $item.Dept
            Title                 = $item.Title
            AccountPassword       = $password
            Enabled               = $true
            ChangePasswordAtLogon = $true
        }
        New-ADUser @params
        $userCreated = $true

        Add-ADGroupMember -Identity $item.Group -Members $item.Sam

        Write-Host "$($item.Sam): created in $($item.OU), added to $($item.Group)"
        $created++
    }
    catch {
        if ($userCreated) {
            Write-Warning "$($item.Sam): created, but NOT added to $($item.Group). Add the membership by hand. $($_.Exception.Message)"
        }
        else {
            Write-Warning "$($item.Sam): failed. $($_.Exception.Message)"
        }
        $failed++
    }
}

Write-Host "Done. Created $created, skipped $skipped, failed $failed."
if ($WhatIfPreference) { Write-Host "(-WhatIf was on, so nothing was actually created.)" }
if ($failed -gt 0) { throw "$failed user(s) failed. See the warnings above." }
