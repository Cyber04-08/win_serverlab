# Lab 04: Group Policy

## Goal
Manage the workstations centrally: remote administration, least-privilege local admin rights, account policy, device control and local admin passwords.

## Done when

- [x] `workstation(remote managemnt)` GPO created and linked to WORKSTATIONS (2026-11-17)
- [x] Remote management GPO renamed to fix the typo and verified with `gpresult /r` on all five clients (WIN11-02 to 05 haven't been on since before it was created)
- [x] Tech Support group is local admin on workstations only (Restricted Groups or Group Policy Preferences)
- [x] Password and account lockout policy set (lockout threshold is currently 0, so accounts never lock)
- [x] USB storage blocked for standard users
- [x] Windows LAPS: schema updated, GPO applied, each client has its own managed local admin password
- [x] Leftover local admin `sam` (from cloning WIN11-01) disabled on all clients by GPO, after LAPS works

## Log

### 2026-12-21
- tuser disabled and moved to Disabled Users ![offboard test](screenshots/offboard-test.png)
- Tested New-LabUsers.ps1 (validation, WhatIf, creation, rerun) and Disable-LabUser.ps1 (WhatIf, offboarding, refusal of master) on DC01 with a test user
- WS - Remote Management applied on WIN11-03
  ![WS - Remote Management applied on WIN11-03](screenshots/gpresult-ws03.png)
- Renamed GPO to WS - Remote Management (link follows the GUID) and verified with gpresult on all five clients

### 2026-12-22
- WS - TechSupport Local Admin (GPP Update) adds TechSupport_GG to local Administrators. Found a leftover local admin account 'sam' from setup; review before LAPS
- rjones locked out after repeated bad passwords
  ![rjones locked out after repeated bad passwords](screenshots/lockout-test.png)
- Default Domain Policy: min length 12, lockout threshold 8, duration and reset 15 min. Tested with rjones (locked, then unlocked)
- scarter denied access to a USB drive
  ![scarter denied access to a USB drive](screenshots/usb-denied.png)
- LAB - USB Block denies all removable storage for LAB users; IT is outside LAB. Tested with scarter (denied) and mbrooks (allowed)
- LAPS password for WIN11-01 stored encrypted in AD
  ![LAPS password for WIN11-01 stored encrypted in AD](screenshots/laps-win11-01.png)

### 2026-12-23
- LAPS passwords encrypted in AD for all five clients
  ![LAPS passwords encrypted in AD for all five clients](screenshots/laps-all-clients.png)
- LAPS live on WIN11-01 to 05. Custom account WLapsAdmin, encrypted, PassDecrypt_GG can read and decrypt
- WIN11-02: Summer disabled by GPO, WLapsAdmin still enabled
  ![WIN11-02: Summer disabled by GPO, WLapsAdmin still enabled](screenshots/old-admin-disabled.png)
