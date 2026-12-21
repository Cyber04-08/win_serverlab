# Lab 03: Identity

## Goal
Give `nwane.local` a realistic structure: users in department OUs and security groups, a Tech Support group for delegated admin, and PowerShell scripts that onboard and offboard users.

## Done when

- [x] LAB OU with ACCOUNTING, HR and STUDENT under it, and an IT OU at the domain root, all protected from accidental deletion.
- [x] Users created in their department OUs with the Department attribute set (mbrooks, dking in IT; jellis in ACCOUNTING; scarter in HR; rjones in STUDENT)
- [x] WORKSTATIONS OU created and WIN11-01 to WIN11-05 moved into it
- [x] One security group per department, with every user in their group
- [x] Tech Support group created outside the Domain Controllers OU
- [x] Department names consistent between OU and attribute (jellis was in ACCOUNTING with Department "Finance"; fixed 2026-12-15, rjones had a blank Department and was set to Student)
- [ ] `New-LabUsers.ps1` places each user in the right OU and group from a Department column in `users.csv`
- [ ] Offboarding script: disable the account, remove its groups, move it to a Disabled Users OU
- [x] `redircmp` so newly joined computers land in WORKSTATIONS
- [x] `New-LabUsers.ps1`, `users.csv` and the offboarding script committed to `scripts/`

## Log
### 2026-11-17
- Created the WORKSTATIONS OU and the `master` domain admin account. Created `rjones` in the STUDENT OU.

### 2026-12-14
- Wrote `New-LabUsers.ps1` and `users.csv` (PowerShell 5.1). The script builds each username from first initial plus last name, skips existing accounts, supports `-WhatIf`, and prompts for a SecureString password with change-at-first-logon. Created mbrooks, jellis, scarter and dking.
- Reorganized users into department OUs under LAB.
- Ran `Get-LabInventory.ps1` to record the real state of DC01. No custom security groups exist yet; the Tech Support group from earlier notes is gone.
- Found DC01 set to sign in automatically as a non-existent account (`rickky`), which showed a "user name or password is incorrect" error at every boot. Set `AutoAdminLogon` to 0 and the default user to `master`.
- set up LabLog, GitHub auth, and re-cloned repo
- Four departments groups and their members
  ![Four departments groups and their members](screenshots/group-members.png)

### 2026-12-15
- TechSupport_GG in the IT OU
  ![TechSupport_GG in the IT OU](screenshots/techsupport-group.png)
- Created TechSupport_GG in the IT OU, direct membership only (mbrooks first), for least privilege
- Moved the IT OU out of LAB so a future help desk delegation on LAB can't reach IT accounts, including TechSupport_GG members. Protection re-enabled, no GPO links affected.
- New computers default to WORKSTATIONS
  ![New computers default to WORKSTATIONS](screenshots/redircmp.png)
- Ran redircmp (elevated session needed) so new computers land in WORKSTATIONS
- Set jellis to Accounting and rjones to Student so Department matches OU for all users
- Wrote the validation half of the onboarding script: checks each CSV row's group and OU exist before anything is created

### 2026-12-21
- Committed `New-LabUsers.ps1`, `Disable-LabUser.ps1` and `users.csv` to `scripts/`. Both scripts support `-WhatIf` and are written for PowerShell 5.1.
- `New-LabUsers.ps1` validates every CSV row first (the Department must match one OU and a `<Department>_GG` group must exist) and stops without creating anything if a row is bad. It then creates each missing user in the department OU, forces a password change at first logon, and adds the user to the department group. Existing accounts are skipped.
- `Disable-LabUser.ps1` records the old OU and groups in the Description, disables the account, removes its groups, and moves it to a Disabled Users OU, creating the OU (protected) if needed. It refuses privileged accounts.
- Not yet tested on DC01, so the two script checkboxes stay open until the test plan below passes.

## Testing the scripts

Run these on DC01 in an elevated PowerShell 5.1 session. To get the scripts onto DC01:

```powershell
cd C:\Users\master\Desktop\LabScripts
$base = "https://raw.githubusercontent.com/Cyber04-08/win_serverlab/main/scripts"
"New-LabUsers.ps1","Disable-LabUser.ps1","users.csv" | ForEach-Object { Invoke-WebRequest "$base/$_" -OutFile ".\$_" -UseBasicParsing }
```

1. `.\New-LabUsers.ps1 -WhatIf` on the real CSV: expect `All 4 rows valid.` and four `Account Already Exists` lines.
2. Copy `users.csv` to `test.csv`, add `Test,User,IT,Tester`, and run `.\New-LabUsers.ps1 -Path .\test.csv -WhatIf`: expect a "What if" line for `tuser` only.
3. Change one Department in `test.csv` to `Finance` and rerun: expect a warning for that row and `Nothing was created.`
4. Fix the file and run it for real: expect a password prompt, then `tuser: created`. Check with `Get-ADUser tuser -Properties Department,Title | Select SamAccountName,Department,Title,DistinguishedName` and `Get-ADGroupMember IT_GG`.
5. `.\Disable-LabUser.ps1 tuser -WhatIf`, then without `-WhatIf`: expect the Disabled Users OU to be created if it doesn't exist yet, `tuser` disabled, out of IT_GG, and moved there. Check the Description for the old OU and groups.
6. `.\Disable-LabUser.ps1 master` must refuse, because `master` is in Domain Admins.
