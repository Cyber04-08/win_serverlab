# Lab 05: File services

## Goal
Department file shares on DC01 with group-based permissions, mapped to users by Group Policy.

## Done when

- [ ] One shared folder per department
- [ ] NTFS permissions granted to groups, not users (AGDLP: accounts in global groups, global groups in domain local groups, domain local groups get the permissions)
- [ ] Drive mapping GPO for each department
- [ ] An HR user is denied access to the Finance share, with a screenshot

## Log

### 2026-12-23
- Disabled sam (WIN11-01) and Summer (WIN11-02 to 05) with GPP Update, targeted by computer name
- Found WinRM stopped and its firewall rules off on WIN11-04. WS - Remote Management needs a fix
- Fixed WS - Remote Management: WinRM service Automatic, listener on 192.168.10.x, inbound 5985 allowed from DC01 only. Invoke-Command works on all five clients
