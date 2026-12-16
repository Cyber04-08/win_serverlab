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
- [ ] `New-LabUsers.ps1`, `users.csv` and the offboarding script committed to `scripts/`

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
