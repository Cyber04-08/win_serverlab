<#
.SYNOPSIS
Offboards a user: disables the account, removes its groups, moves it to the Disabled Users OU.

.DESCRIPTION
Steps, in order:
  1. Write the old OU and group list into the account's Description, so you can
     restore the user later.
  2. Disable the account.
  3. Remove every group membership except Domain Users (the primary group can't be removed).
  4. Move the account to the Disabled Users OU at the domain root. The OU is created,
     protected from accidental deletion, if it doesn't exist yet.

The script refuses to touch accounts that belong to Domain Admins, Enterprise Admins,
Schema Admins or Administrators. Offboard those by hand.

Group membership is baked into a user's logon token, so an already signed-in user keeps
their old access until they sign out. Disabling stops new logons only.

.PARAMETER SamAccountName
Username of the account to offboard, for example tuser.

.PARAMETER DisabledOUName
Name of the OU that disabled accounts move to. Defaults to "Disabled Users".

.EXAMPLE
.\Disable-LabUser.ps1 tuser -WhatIf
Preview every step. Nothing changes.

.EXAMPLE
.\Disable-LabUser.ps1 tuser
Offboard tuser.

.NOTES
Run in an elevated PowerShell 5.1 session on DC01 as a Domain Admin.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory, Position = 0)]
    [string]$SamAccountName,

    [string]$DisabledOUName = 'Disabled Users'
)

Import-Module ActiveDirectory
$ErrorActionPreference = 'Stop'

$domainDN = (Get-ADDomain).DistinguishedName
$targetOU = "OU=$DisabledOUName,$domainDN"

# --- Find the user and check it is safe to offboard --------------------------
$user = Get-ADUser -Filter "SamAccountName -eq '$SamAccountName'" -Properties Description, Enabled
if (-not $user) { throw "No account named $SamAccountName" }

if (-not $user.Enabled -and $user.DistinguishedName -like "*,$targetOU") {
    Write-Host "$SamAccountName is already offboarded."
    return
}

$groups = @(Get-ADPrincipalGroupMembership -Identity $user)

$privileged = 'Domain Admins', 'Enterprise Admins', 'Schema Admins', 'Administrators'
$blocked    = @($groups | Where-Object { $privileged -contains $_.Name })
if ($blocked.Count -gt 0) {
    throw "$SamAccountName is in $(($blocked | ForEach-Object Name) -join ', '). Offboard privileged accounts by hand."
}

# --- Make sure the Disabled Users OU exists -----------------------------------
try {
    $null = Get-ADOrganizationalUnit -Identity $targetOU
}
catch {
    if ($PSCmdlet.ShouldProcess($targetOU, 'Create the Disabled Users OU (protected from accidental deletion)')) {
        New-ADOrganizationalUnit -Name $DisabledOUName -Path $domainDN -ProtectedFromAccidentalDeletion $true
        Write-Host "Created $targetOU"
    }
}

# --- Offboard -----------------------------------------------------------------
$removable  = @($groups | Where-Object { $_.Name -ne 'Domain Users' })
$groupNames = ($removable | ForEach-Object Name) -join ', '
$oldOU      = ($user.DistinguishedName -split ',', 2)[1]
$note       = "Disabled $(Get-Date -Format 'yyyy-MM-dd') by $env:USERNAME. Was in $oldOU. Groups: $groupNames"

if ($PSCmdlet.ShouldProcess($SamAccountName, "Record old OU and groups in Description: $note")) {
    Set-ADUser -Identity $user -Description $note
}

if ($PSCmdlet.ShouldProcess($SamAccountName, 'Disable the account')) {
    Disable-ADAccount -Identity $user
    Write-Host "${SamAccountName}: disabled"
}

if ($removable.Count -gt 0) {
    if ($PSCmdlet.ShouldProcess($SamAccountName, "Remove from groups: $groupNames")) {
        Remove-ADPrincipalGroupMembership -Identity $user -MemberOf $removable -Confirm:$false
        Write-Host "${SamAccountName}: removed from $groupNames"
    }
}

if ($PSCmdlet.ShouldProcess($SamAccountName, "Move to $targetOU")) {
    Move-ADObject -Identity $user.DistinguishedName -TargetPath $targetOU
    Write-Host "${SamAccountName}: moved to $targetOU"
}

if ($WhatIfPreference) { Write-Host "(-WhatIf was on, so nothing was actually changed.)" }
