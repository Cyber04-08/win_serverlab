# win_serverlab

A hands-on Windows Server 2025 lab: a single-forest Active Directory domain (`nwane.local`) on VirtualBox, built up one lab at a time and documented as I go.

Everything here is meant to be reproducible: scripts to build and check the lab, notes on what I learned, and a write-up of each lab.

## Labs

The labs run in order. Each one has a "done when" checklist in its README, and the next lab doesn't start until every box in the current one is checked.

| # | Lab | Goal | Done when | Status |
|---|-----|------|-----------|--------|
| 01 | [Install and baseline](labs/01-install-and-baseline) | Install Server 2025, Core and Desktop Experience | Both VMs installed and configured | Done |
| 02 | [Active Directory](labs/02-active-directory) | DC01 with AD DS, DNS and DHCP, five domain-joined Windows 11 clients | `dcdiag` passes and all clients join and lease addresses | Done |
| 03 | [Identity](labs/03-identity) | Department OUs and groups, Tech Support group, scripted onboarding and offboarding | Every user is in a department OU and group, and scripts create and disable users | In progress (3 of 10) |
| 04 | [Group Policy](labs/04-group-policy) | Remote management, Tech Support as local admin, password and lockout policy, USB block, Windows LAPS | `gpresult /r` on all five clients shows every GPO applied | In progress (1 of 6) |
| 05 | [File services](labs/05-file-services) | Department shares with group-based permissions and mapped drives | An HR user is denied the Finance share | Not started |
| 06 | [Network](labs/06-network) | pfSense in front of the lab, NAT adapter removed from DC01 | Clients reach the internet through pfSense and `dcdiag` still passes | Not started |
| 07 | [Backup and recovery](labs/07-backup-and-recovery) | AD Recycle Bin, system state backup, snapshot routine | A deleted OU is restored and DC01 is recovered from backup | Not started |
| 08 | [Security](labs/08-security) | Audit policy, Sysmon, central logs, attacks from Kali and their fixes | Each attack is detected in the logs, fixed, and rerun to prove the fix | In progress (1 of 10) |

**Up next:** Lab 03.

The order follows dependencies: the Tech Support GPO in Lab 04 needs the group from Lab 03, mapped drives need the shares from Lab 05, the network change in Lab 06 settles before detection is built on it, and backups in Lab 07 come before attacking the domain in Lab 08.

## Lab environment

| Item | Detail |
|---|---|
| Host | HP Z2 SFF G4, Windows 11 Pro, 16 GB RAM, Oracle VirtualBox |
| Domain | `nwane.local` (NetBIOS `NWANE`), Windows Server 2025 functional level |
| DC01 | Windows Server 2025 Standard Evaluation (Desktop Experience), 192.168.10.10 |
| Clients | WIN11-01 to WIN11-05, Windows 11 Pro, DHCP from DC01 |
| Network | VirtualBox Internal Network `labnet`, 192.168.10.0/24 |

## Session routine

Every lab session ends the same way:

1. Take a VirtualBox snapshot named after what was finished, for example `Lab 03: groups created`.
2. Add a dated line to the lab's log.
3. Commit and push.

[`scripts/LabLog.ps1`](scripts/LabLog.ps1) makes steps 2 and 3 quick from the host PC:

```powershell
labstatus                                   # where am I, what's left
lablog "Created HR, IT and Accounting groups"
labdone "One security group per department" # tick the checklist item
labshot hr-groups "HR group members in ADUC" # newest Win+Shift+S screenshot
labsave                                     # commit and push
```

At the end of each lab, run [`scripts/Get-LabInventory.ps1`](scripts/Get-LabInventory.ps1) on DC01 and record the results, so the repo shows what's actually on the server.

## Later

Ideas that come up mid-lab go here, not into the current lab. Nothing on this list starts until Lab 08 is done.

- Lab 01 footprint comparison: disk, RAM and services, Server Core vs Desktop Experience
- Ubuntu server VM (nginx is installed on `ubuntu-lab`) joined to the lab network
- WSUS for patching clients that have no internet
- Server Core member server managed remotely
- SMB over QUIC and other Server 2025 networking features
- Hyper-V and Windows containers (needs nested virtualization, not practical on this host)
- Second domain controller and replication

## Repo layout

```
docs/     Lab design and host setup
labs/     One folder per lab, each with a README, checklist and log
scripts/  PowerShell helpers (inventory, user creation, VM builders)
notes/    Scratch notes and things learned
```

## Requirements

- A host with about 16 GB of RAM (run DC01 plus two or three clients at a time)
- Oracle VirtualBox
- Windows Server 2025 and Windows 11 evaluation ISOs from the Microsoft Evaluation Center
- Windows PowerShell 5.1 (built into Server 2025) with the ActiveDirectory, GroupPolicy and DhcpServer modules

## Safety

This is a lab. Don't commit passwords, product keys, ISO files, or disk images. The `.gitignore` blocks the common ones.

## License

MIT
