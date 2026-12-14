<#
    LabLog.ps1
    Small helpers for documenting win_serverlab from the host PC (not from inside a VM).

    Load it in every PowerShell window by adding this line to your profile ($PROFILE):
        . "$HOME\win_serverlab\scripts\LabLog.ps1"

    Commands:
        labstatus                      Current lab, how far along it is, and its open tasks
        lablog  "what you did"         Add a dated line to the current lab's Log
        labdone "part of a task"       Tick the matching checklist item in the current lab
        labshot name "caption"         Copy your newest screenshot into the lab and log it
        labsave ["commit message"]     Commit everything and push it to GitHub

    The "current lab" is the first lab whose checklist still has an open box.
    Add -Lab 04 to any command to work on a different lab.
    The Log section must stay the last section of each lab README.

    Works in Windows PowerShell 5.1 and PowerShell 7. Needs Git on the PATH.
#>

$script:LabRepo = if ($env:LABREPO) { $env:LABREPO } else { Join-Path $HOME 'win_serverlab' }
$script:Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Get-LabReadme {
    param([string]$Lab)
    $labsDir = Join-Path $script:LabRepo 'labs'
    if (-not (Test-Path $labsDir)) { throw "Can't find $labsDir. Clone the repo there, or set `$env:LABREPO to where it is." }
    $dirs = Get-ChildItem $labsDir -Directory | Sort-Object Name
    if ($Lab) {
        $dir = $dirs | Where-Object { $_.Name -like "$Lab*" } | Select-Object -First 1
        if (-not $dir) { throw "No lab folder starts with '$Lab'." }
    } else {
        $dir = $dirs | Where-Object {
            $readme = Join-Path $_.FullName 'README.md'
            (Test-Path $readme) -and ((Get-Content $readme -Raw) -match '(?m)^\s*- \[ \]')
        } | Select-Object -First 1
        if (-not $dir) { throw 'Every lab checklist is complete. Use -Lab to pick one.' }
    }
    Join-Path $dir.FullName 'README.md'
}

function Read-LabFile([string]$Path) { [IO.File]::ReadAllText($Path) }
function Write-LabFile([string]$Path, [string]$Text) { [IO.File]::WriteAllText($Path, $Text, $script:Utf8NoBom) }
function Get-Newline([string]$Text) { if ($Text.Contains("`r`n")) { "`r`n" } else { "`n" } }

function Show-LabStatus {
    param([string]$Lab)
    $path = Get-LabReadme $Lab
    $lines = (Read-LabFile $path) -split "`r?`n"
    $done = @($lines | Where-Object { $_ -match '^\s*- \[[xX]\] ' })
    $open = @($lines | Where-Object { $_ -match '^\s*- \[ \] ' })
    $name = Split-Path (Split-Path $path -Parent) -Leaf
    Write-Host ""
    Write-Host ("{0}: {1} of {2} done" -f $name, $done.Count, ($done.Count + $open.Count)) -ForegroundColor Cyan
    foreach ($line in $open) { Write-Host ('  [ ] ' + ($line -replace '^\s*- \[ \] ', '')) }
    Write-Host ""
}

function Add-LabLog {
    param([Parameter(Mandatory = $true, Position = 0)][string]$Message, [string]$Lab)
    $path = Get-LabReadme $Lab
    $text = Read-LabFile $path
    $nl = Get-Newline $text
    $today = Get-Date -Format 'yyyy-MM-dd'
    $text = $text.Replace('_Add dated entries as you go._', '').TrimEnd()
    if ($text -notmatch '(?m)^## Log\s*$') { $text += "$nl$nl## Log" }
    if ($text -notmatch "(?m)^### $today\s*$") { $text += "$nl$nl### $today" }
    $text += "$nl- $Message$nl"
    Write-LabFile $path $text
    Write-Host "Logged in $(Split-Path (Split-Path $path -Parent) -Leaf): $Message" -ForegroundColor Green
}

function Complete-LabTask {
    param([Parameter(Mandatory = $true, Position = 0)][string]$Match, [string]$Lab)
    $path = Get-LabReadme $Lab
    $text = Read-LabFile $path
    $nl = Get-Newline $text
    $lines = $text -split "`r?`n"
    $hits = @()
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^\s*- \[ \] ' -and $lines[$i].IndexOf($Match, [StringComparison]::OrdinalIgnoreCase) -ge 0) { $hits += $i }
    }
    if ($hits.Count -eq 0) { Write-Warning "No open task contains '$Match'. Run labstatus to see the open tasks."; return }
    if ($hits.Count -gt 1) {
        Write-Warning 'More than one open task matches. Use more of the wording:'
        foreach ($i in $hits) { Write-Host ('  ' + $lines[$i].Trim()) }
        return
    }
    $lines[$hits[0]] = $lines[$hits[0]] -replace '- \[ \] ', '- [x] '
    Write-LabFile $path ($lines -join $nl)
    Write-Host ('Ticked: ' + ($lines[$hits[0]] -replace '^\s*- \[x\] ', '')) -ForegroundColor Green
}

function Add-LabScreenshot {
    param(
        [Parameter(Mandatory = $true, Position = 0)][string]$Name,
        [Parameter(Position = 1)][string]$Caption,
        [string]$Lab
    )
    $shots = Join-Path ([Environment]::GetFolderPath('MyPictures')) 'Screenshots'
    $src = Get-ChildItem (Join-Path $shots '*') -Include '*.png', '*.jpg' -File -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $src) { Write-Warning "No screenshots in $shots. Take one with Win+Shift+S first."; return }
    $age = (Get-Date) - $src.LastWriteTime
    if ($age.TotalMinutes -gt 15) { Write-Warning ("Your newest screenshot is {0:N0} minutes old ({1}). Check it's the right one." -f $age.TotalMinutes, $src.Name) }

    $path = Get-LabReadme $Lab
    $dir = Join-Path (Split-Path $path -Parent) 'screenshots'
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $slug = ($Name.ToLower() -replace '[^a-z0-9\-]+', '-').Trim('-')
    $file = $slug + $src.Extension.ToLower()
    Copy-Item $src.FullName (Join-Path $dir $file) -Force
    if (-not $Caption) { $Caption = $Name }
    Add-LabLog -Lab $Lab -Message "$Caption`n  ![$Caption](screenshots/$file)"
}

function Save-Lab {
    param([Parameter(Position = 0)][string]$Message)
    Push-Location $script:LabRepo
    try {
        git add -A
        $staged = git diff --cached --name-only
        if (-not $staged) { Write-Host 'Nothing new to save.'; return }
        Write-Host 'Saving:' -ForegroundColor Cyan
        $staged | ForEach-Object { Write-Host "  $_" }
        if (-not $Message) {
            $labName = try { Split-Path (Split-Path (Get-LabReadme) -Parent) -Leaf } catch { 'labs' }
            $Message = "$labName`: log for $(Get-Date -Format 'yyyy-MM-dd')"
        }
        git commit -m $Message --quiet
        if ($LASTEXITCODE -ne 0) { Write-Warning 'Commit failed. Read the git message above.'; return }
        git pull --rebase --quiet
        if ($LASTEXITCODE -ne 0) { Write-Warning 'Pull failed, so nothing was pushed. Read the git message above.'; return }
        git push --quiet
        if ($LASTEXITCODE -eq 0) { Write-Host "Pushed to GitHub: $Message" -ForegroundColor Green }
        else { Write-Warning 'Push failed. Read the git message above.' }
    } finally { Pop-Location }
}

Set-Alias labstatus Show-LabStatus
Set-Alias lablog Add-LabLog
Set-Alias labdone Complete-LabTask
Set-Alias labshot Add-LabScreenshot
Set-Alias labsave Save-Lab
