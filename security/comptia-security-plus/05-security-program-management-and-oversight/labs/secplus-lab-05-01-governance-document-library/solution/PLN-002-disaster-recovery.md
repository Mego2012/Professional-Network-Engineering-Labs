---
id: PLN-002
type: plan
title: IT Disaster Recovery Plan
owner: IT Operations Manager
approver: CISO
version: 1.0
status: approved
effective: 2026-12-29
next_review: 2027-12-29
classification: confidential
parent: POL-001
covers: disaster-recovery
---
# PLN-002 IT Disaster Recovery Plan (summary)

| System (priority order) | Supports (BCP process) | RTO | RPO | Recovery strategy | Runbook |
|---|---|---|---|---|---|
| Identity (AD / IdP) | Everything | 2 h | 15 min | Second domain controller at the DR site | DR-RB-01 |
| Order management database | Order intake | 4 h | 15 min | Log shipping to the DR site | DR-RB-02 |
| Dispatch application | Dispatch scheduling | 8 h | 1 h | Restore VM from replicated backup | DR-RB-03 |
| File server | Supporting | 24 h | 24 h | Restore from immutable backup | DR-RB-04 |

- **Activation:** the IT Operations Manager, after the BCP is invoked or when a site or core system is lost.
- **Roles:** DR coordinator, infrastructure team, application owners, communications lead (from the BCP).
- **Testing:** restore test per system every quarter; full DR-site failover exercise yearly. Update after each
  test and after every infrastructure change that affects recovery.
