---
id: RBK-001
type: procedure
title: Runbook — Suspected Ransomware on a Workstation
owner: SOC Lead
approver: CISO
version: 1.1
status: approved
effective: 2026-06-10
next_review: 2027-06-10
classification: confidential
parent: POL-005
---
# RBK-001 Runbook — Suspected Ransomware on a Workstation

| Step | Action | Tool | Done when |
|---|---|---|---|
| 1 | Isolate the host from the network through EDR network containment | EDR console | Host shows "contained" |
| 2 | Disable the logged-on user's account and revoke sessions | IdP admin | Sign-ins blocked |
| 3 | Collect volatile evidence (memory image) before power-off | Approved memory tool | Hash recorded |
| 4 | Check file shares for mass renames from that account | File server audit logs | Scope recorded |
| 5 | Open a major incident and page the incident manager | ITSM | Incident number issued |
| 6 | Restore from the last clean backup only after root cause is known | Backup console | Restore verified |
