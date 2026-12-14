# Lab 08: Security

## Goal
Attack the lab from a Kali VM on `labnet`, detect each attack in the logs, fix the root cause, and rerun the attack to prove the fix. The Kali VM stays on the isolated lab network only.

## Done when

- [x] Default DC auditing on: logon success and failure, account lockout, user and group management, Kerberos service tickets
- [ ] Advanced audit policy pushed by GPO to DC01 and the clients
- [ ] Sysmon on DC01 and two clients
- [ ] Logs collected in one place (Windows Event Forwarding, Wazuh if RAM allows)
- [ ] Kali VM on `labnet`
- [ ] Password spray: detected (4625, 4740), fixed, rerun
- [ ] Kerberoasting: detected (4769 with RC4), fixed, rerun
- [ ] AS-REP roasting: detected (4768), fixed, rerun
- [ ] Rogue Domain Admins member: detected (4728), removed, root cause found
- [ ] Short incident report for each scenario

## Log
_Add dated entries as you go._
