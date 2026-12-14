<#
    Get-LabInventory.ps1
    Read-only snapshot of the nwane.local lab.
    Run on DC01 in an elevated Windows PowerShell 5.1 window.
    It changes nothing in AD, DNS, DHCP or Group Policy.
    Output: LabInventory.txt on the Desktop, also copied to the clipboard.
#>

$ErrorActionPreference = 'Continue'
$out    = Join-Path ([Environment]::GetFolderPath('Desktop')) 'LabInventory.txt'
$report = New-Object System.Collections.Generic.List[string]

function Add-Section {
    param([string]$Title, [scriptblock]$Body)
    $report.Add('')
    $report.Add("===== $Title =====")
    try {
        $result = & $Body | Out-String -Width 250
        if ([string]::IsNullOrWhiteSpace($result)) { $result = '(nothing found)' }
        $report.Add($result.TrimEnd())
    } catch {
        $report.Add("ERROR: $($_.Exception.Message)")
    }
}

Import-Module ActiveDirectory, GroupPolicy -ErrorAction SilentlyContinue

$domain  = Get-ADDomain
$created = (Get-ADObject $domain.DistinguishedName -Properties whenCreated).whenCreated.AddHours(1)
$report.Add("Lab inventory for $($domain.DNSRoot), taken $(Get-Date -Format 'yyyy-MM-dd HH:mm') on $env:COMPUTERNAME")

Add-Section 'Domain and forest' {
    $domain | Select-Object DNSRoot, NetBIOSName, DomainMode, PDCEmulator, ComputersContainer, UsersContainer
    Get-ADForest | Select-Object ForestMode, SchemaMaster
}

Add-Section 'Organizational units' {
    Get-ADOrganizationalUnit -Filter * -Properties ProtectedFromAccidentalDeletion |
        Sort-Object DistinguishedName |
        Select-Object Name, ProtectedFromAccidentalDeletion, DistinguishedName | Format-Table -AutoSize
}

Add-Section 'Users' {
    Get-ADUser -Filter * -Properties Enabled, Department, LastLogonDate, whenCreated |
        Sort-Object DistinguishedName |
        Select-Object SamAccountName, Enabled, Department, LastLogonDate, whenCreated, DistinguishedName |
        Format-Table -AutoSize
}

Add-Section 'Groups created after the domain' {
    Get-ADGroup -Filter * -Properties whenCreated, Members |
        Where-Object { $_.whenCreated -gt $created } |
        ForEach-Object {
            [pscustomobject]@{
                Name     = $_.Name
                Scope    = $_.GroupScope
                Members  = (($_.Members | ForEach-Object { ($_ -split ',')[0] -replace '^CN=' }) -join ', ')
                Location = $_.DistinguishedName
            }
        } | Format-Table -AutoSize -Wrap
}

Add-Section 'Privileged group members' {
    foreach ($g in 'Domain Admins', 'Enterprise Admins', 'Schema Admins', 'Administrators') {
        "$g : " + ((Get-ADGroupMember $g | Select-Object -ExpandProperty SamAccountName) -join ', ')
    }
}

Add-Section 'Computers' {
    Get-ADComputer -Filter * -Properties OperatingSystem, IPv4Address, LastLogonDate |
        Sort-Object Name |
        Select-Object Name, OperatingSystem, IPv4Address, LastLogonDate, DistinguishedName |
        Format-Table -AutoSize
}

Add-Section 'Group Policy objects' {
    Get-GPO -All | Sort-Object DisplayName |
        Select-Object DisplayName, GpoStatus, CreationTime, ModificationTime | Format-Table -AutoSize
}

Add-Section 'GPO links by location' {
    $targets = @($domain.DistinguishedName) + (Get-ADOrganizationalUnit -Filter * | Select-Object -ExpandProperty DistinguishedName)
    foreach ($t in $targets) {
        $links = (Get-GPInheritance -Target $t).GpoLinks
        if ($links) {
            "$t : " + (($links | ForEach-Object { "$($_.DisplayName) (enabled=$($_.Enabled))" }) -join '; ')
        }
    }
}

Add-Section 'Password and lockout policy' {
    Get-ADDefaultDomainPasswordPolicy |
        Select-Object MinPasswordLength, PasswordHistoryCount, MaxPasswordAge, ComplexityEnabled,
                      LockoutThreshold, LockoutDuration, LockoutObservationWindow
    Get-ADFineGrainedPasswordPolicy -Filter * |
        Select-Object Name, Precedence, MinPasswordLength, LockoutThreshold, AppliesTo
}

Add-Section 'AD Recycle Bin' {
    $f = Get-ADOptionalFeature -Filter "Name -eq 'Recycle Bin Feature'"
    if ($f.EnabledScopes.Count -gt 0) { 'Enabled' } else { 'Not enabled' }
}

Add-Section 'Windows LAPS' {
    $attr = Get-ADObject -SearchBase (Get-ADRootDSE).schemaNamingContext `
        -Filter "lDAPDisplayName -eq 'msLAPS-PasswordExpirationTime'"
    if ($attr) {
        'Schema extended for Windows LAPS. Computers with a managed password:'
        Get-ADComputer -Filter * -Properties 'msLAPS-PasswordExpirationTime' |
            Where-Object { $_.'msLAPS-PasswordExpirationTime' } | Select-Object -ExpandProperty Name
    } else {
        'Windows LAPS schema not extended'
    }
}

Add-Section 'Installed roles and features' {
    Get-WindowsFeature | Where-Object Installed | Select-Object Name, DisplayName | Format-Table -AutoSize
}

Add-Section 'SMB shares' {
    Get-SmbShare | Select-Object Name, Path, Description | Format-Table -AutoSize
}

Add-Section 'DNS zones' {
    Get-DnsServerZone | Select-Object ZoneName, ZoneType, IsDsIntegrated, IsReverseLookupZone | Format-Table -AutoSize
}

Add-Section 'DHCP' {
    Get-DhcpServerInDC
    $scopes = Get-DhcpServerv4Scope
    $scopes | Format-Table -AutoSize
    foreach ($s in $scopes) {
        Get-DhcpServerv4OptionValue -ScopeId $s.ScopeId | Select-Object OptionId, Name, Value | Format-Table -AutoSize
        Get-DhcpServerv4Lease -ScopeId $s.ScopeId |
            Select-Object IPAddress, HostName, AddressState, LeaseExpiryTime | Format-Table -AutoSize
    }
}

Add-Section 'Network adapters on this server' {
    Get-NetIPConfiguration | Select-Object InterfaceAlias,
        @{ n = 'IPv4';    e = { $_.IPv4Address.IPAddress -join ', ' } },
        @{ n = 'Gateway'; e = { $_.IPv4DefaultGateway.NextHop -join ', ' } },
        @{ n = 'DNS';     e = { $_.DNSServer.ServerAddresses -join ', ' } } | Format-Table -AutoSize
}

Add-Section 'Logging and monitoring' {
    Get-Service -Name 'Sysmon*', 'Wecsvc', 'WinRM' -ErrorAction SilentlyContinue |
        Select-Object Name, Status, StartType | Format-Table -AutoSize
    auditpol /get /category:"Logon/Logoff","Account Logon","Account Management"
}

Add-Section 'Backups' {
    if (Get-Command Get-WBSummary -ErrorAction SilentlyContinue) {
        Get-WBSummary | Select-Object LastSuccessfulBackupTime, LastBackupResultHR, NumberOfVersions
    } else {
        'Windows Server Backup not installed'
    }
}

Add-Section 'Scripts and CSV files on this server' {
    Get-ChildItem -Path 'C:\Users\*\Desktop', 'C:\Users\*\Documents', 'C:\Scripts', 'C:\Lab' `
        -Include '*.ps1', '*.csv' -Recurse -ErrorAction SilentlyContinue |
        Select-Object FullName, LastWriteTime, Length | Format-Table -AutoSize
}

Add-Section 'Automatic sign-in (Winlogon)' {
    $w = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
    [pscustomobject]@{
        AutoAdminLogon        = $w.AutoAdminLogon
        DefaultUserName       = $w.DefaultUserName
        DefaultDomainName     = $w.DefaultDomainName
        DefaultPasswordStored = ($w.PSObject.Properties.Name -contains 'DefaultPassword')
        AutoLogonCount        = $w.AutoLogonCount
        LastUsedUsername      = $w.LastUsedUsername
    } | Format-List
}

Add-Section 'dcdiag (errors only)' { dcdiag /q }

$report | Set-Content -Path $out -Encoding UTF8
($report -join "`r`n") | Set-Clipboard
Write-Host "Saved to $out and copied to the clipboard." -ForegroundColor Green
