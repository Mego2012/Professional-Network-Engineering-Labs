---
id: STD-003
type: standard
title: Linux Server Security Baseline
owner: IT Operations Manager
approver: CISO
version: 1.0
status: approved
effective: 2026-07-01
next_review: 2027-07-01
classification: internal
parent: POL-001
---
# STD-003 Linux Server Security Baseline

The baseline is the minimum configuration every Linux server must meet before production. It is derived from
a public benchmark (see GDL-001) and tailored; deviations need an exception.

| ID | Setting |
|---|---|
| LNX-01 | `PermitRootLogin no` and `PasswordAuthentication no` in sshd |
| LNX-02 | Host firewall enabled, default deny inbound |
| LNX-03 | Automatic security updates enabled |
| LNX-04 | auditd installed and running; logs forwarded to the SIEM |
| LNX-05 | Time synchronised to the internal NTP servers |
| LNX-06 | No unused network services listening |
