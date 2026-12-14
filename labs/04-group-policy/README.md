# Lab 04: Group Policy

## Goal
Manage the workstations centrally: remote administration, least-privilege local admin rights, account policy, device control and local admin passwords.

## Done when

- [x] `workstation(remote managemnt)` GPO created and linked to WORKSTATIONS (2026-11-17)
- [ ] Remote management GPO renamed to fix the typo and verified with `gpresult /r` on all five clients (WIN11-02 to 05 haven't been on since before it was created)
- [ ] Tech Support group is local admin on workstations only (Restricted Groups or Group Policy Preferences)
- [ ] Password and account lockout policy set (lockout threshold is currently 0, so accounts never lock)
- [ ] USB storage blocked for standard users
- [ ] Windows LAPS: schema updated, GPO applied, each client has its own managed local admin password

## Log
_Add dated entries as you go._
