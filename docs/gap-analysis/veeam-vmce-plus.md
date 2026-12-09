# Gap Analysis — Veeam VMCE+ (VBR v13)

Registry: [`certifications/veeam-vmce-plus.yaml`](../../certifications/veeam-vmce-plus.yaml) · Track: [`veeam/`](../../veeam/README.md) (6 modules, 6 labs)
Generated from `python3 tools/coverage.py --gaps veeam-vmce-plus` on 2026-12-09. Re-run the tool after every change; the tool is the source of truth.

Veeam publishes no VMCE+ exam objective list. The registry uses the 16 official learning objectives of
*Veeam Backup & Replication v13: Configure, Manage, and Recover* (the mandatory VMCE+ course). VMCE+ also needs the
Veeam ONE and Veeam Recovery Orchestrator courses, whose objectives are not public and are **not** in the registry
(see the last section).

A topic is **complete** when it has theory (a module mapped with `modules:`) **and** at least 3 labs that cover the
levels fundamentals, intermediate and advanced. Labs are mapped only to topics the learner configures, verifies or
troubleshoots hands-on. None of the 6 labs has a `level` in `lab.yaml` yet (the modules are in
`tools/lab-rule-pending.txt`), so no topic can reach "complete" until the levels are set and two more labs per
module exist.

## Summary

| Metric | Value |
|---|---|
| Topics (leaf objectives) | 16 |
| Topics with theory | 12 |
| Topics with ≥ 1 lab | 11 |
| Topics complete (theory + 3 labs at 3 levels) | 0 |
| Topics missing (no theory, no lab) | 4 |
| Labs mapped | 6 of 6 |
| **Completion** | **0.0 %** |

Theory mapping:

| Topic | Module(s) |
|---|---|
| 1.1 Data protection strategy | [02](../../veeam/02-repositories-and-immutability/README.md) (3-2-1-1-0 rule), [05](../../veeam/05-replication-and-disaster-recovery/README.md) (RPO/RTO protection ladder) |
| 1.2 Core components | [01](../../veeam/01-architecture-and-deployment/README.md) |
| 1.4, 1.5 Backup and backup copy jobs, agents | [03](../../veeam/03-backup-jobs-and-agents/README.md) |
| 1.7, 1.8 Replication, backup vs replica vs CDP | [05](../../veeam/05-replication-and-disaster-recovery/README.md) |
| 1.9 SureBackup and immutability | [02](../../veeam/02-repositories-and-immutability/README.md), [04](../../veeam/04-restore-and-recovery-verification/README.md) |
| 1.10 Security concepts | [01](../../veeam/01-architecture-and-deployment/README.md) (service accounts, trust boundary), [06](../../veeam/06-security-monitoring-and-automation/README.md) (MFA, four-eyes, roles) |
| 1.11 Malware detection | [06](../../veeam/06-security-monitoring-and-automation/README.md) |
| 1.12 Recovery | [04](../../veeam/04-restore-and-recovery-verification/README.md) |
| 1.14 Monitoring, reporting, alerting | [06](../../veeam/06-security-monitoring-and-automation/README.md) |
| 1.16 Basic troubleshooting | [01](../../veeam/01-architecture-and-deployment/README.md) (troubleshooting flow and log locations) |

Lab mapping:

| Lab | Topics |
|---|---|
| [vbr-lab-01-01-deploy-backup-server](../../veeam/01-architecture-and-deployment/labs/vbr-lab-01-01-deploy-backup-server/README.md) | 1.2, 1.10, 1.16 |
| [vbr-lab-02-01-hardened-linux-repository](../../veeam/02-repositories-and-immutability/labs/vbr-lab-02-01-hardened-linux-repository/README.md) | 1.4, 1.9, 1.10 |
| [vbr-lab-03-01-hyperv-and-agent-backup](../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-01-hyperv-and-agent-backup/README.md) | 1.4, 1.5 |
| [vbr-lab-04-01-restore-and-surebackup](../../veeam/04-restore-and-recovery-verification/labs/vbr-lab-04-01-restore-and-surebackup/README.md) | 1.9, 1.11 (secure restore), 1.12 |
| [vbr-lab-05-01-hyperv-replication-failover](../../veeam/05-replication-and-disaster-recovery/labs/vbr-lab-05-01-hyperv-replication-failover/README.md) | 1.7, 1.8 |
| [vbr-lab-06-01-security-monitoring-automation](../../veeam/06-security-monitoring-and-automation/labs/vbr-lab-06-01-security-monitoring-automation/README.md) | 1.10, 1.11, 1.14 |

## Missing topics (no theory and no labs)

| Id | Official text | Proposed module |
|---|---|---|
| 1.3 | Configure and manage the Veeam Software Appliance | **Existing** `veeam/01-architecture-and-deployment` — today it only compares the appliance with a Windows install (one table row). Add a Key Concepts section: appliance ISO deployment, Host Management web UI, the security officer role, built-in MFA, OS updates managed by Veeam, adding the appliance as a hardened repository/proxy, migrating a Windows VBR v12 configuration to the appliance with a configuration backup. Alternative: **NEW** `veeam/07-software-appliance` if the section grows beyond ~120 lines. |
| 1.6 | Configure unstructured data backup jobs (NAS/SMB shares, etc) | **NEW** `veeam/07-unstructured-data-backup` (file share and NAS backup: unstructured data sources, file proxy and cache repository, change tracking, short-term and archive retention, object storage backup, instant file share recovery, restore of a whole share vs individual files). Can run on an in-box Windows SMB share or a Linux NFS export. |
| 1.13 | Articulate the enterprise products Veeam has developed plug-ins for | **NEW** `veeam/08-plug-ins-and-enterprise-applications` (Veeam Plug-ins for Oracle RMAN, SAP HANA, SAP on Oracle, Microsoft SQL Server log backup integration, IBM Db2; how plug-in backups land in a VBR repository and are restored; licensing per instance). Labs can use PostgreSQL/SQL Server Express for the hands-on part and Oracle XE (free) for RMAN. |
| 1.15 | Implement the enterprise manager | **NEW** `veeam/09-enterprise-manager` (installation on Windows, adding backup servers, roles, self-service restore portal, file-level restore for help desk, encryption key management / password loss protection, vSphere self-service, Enterprise Manager REST API). Module 01 only names the component; Module 03 mentions password loss protection. |

## Topics needing labs

Every mapped topic needs 3 labs at the three levels. All existing labs still lack `level`, so the "levels" column
below proposes which level the existing lab should become.

| Id | Labs now | Labs needed | Suggested lab ideas at the missing levels |
|---|---|---|---|
| 1.1 | 0 | 3 | F: write a 3-2-1-1-0 design for a 10-VM site and verify it in VBR (primary job + backup copy + hardened repo). I: SOBR with capacity tier (MinIO, S3 Object Lock) in copy mode. A: ransomware tabletop — prove that one copy survives deletion of the primary repository and of the VBR server. |
| 1.2 | 1 (01-01 → F) | 2 | I: distributed deployment — separate VMware/Hyper-V off-host proxy, gateway server for an SMB repository, mount server on the repository. A: size proxies and repositories from task counts and prove the bottleneck with job statistics (Source/Proxy/Network/Target). |
| 1.3 | 0 | 3 | F: deploy the Software Appliance from ISO and complete initial setup with MFA. I: add a second appliance as hardened repository/proxy and patch through the Host Management UI. A: migrate a Windows-based VBR config to the appliance via configuration backup restore and fix the broken credentials/certificates. |
| 1.4 | 2 (02-01, 03-01) | 1 + levels | Set 03-01 → F, 02-01 → I. A: periodic backup copy with GFS to object storage plus a job-chaining design that meets a backup window, with a fault (copy interval shorter than source job). |
| 1.5 | 1 (03-01 → I) | 2 | F: standalone Veeam Agent for Windows/Linux with local recovery media and bare-metal restore. A: agent backup policy for a Linux server with pre/post scripts, plus a failover-cluster agent job; troubleshoot an agent that cannot reach the repository. |
| 1.6 | 0 | 3 | F: NAS backup of a Windows SMB share to a repository with a cache repository. I: NFS share with archive retention to object storage. A: instant file share recovery and rollback of a ransomware-encrypted share to a point in time. |
| 1.7 | 1 (05-01 → A) | 2 | F: single-VM Hyper-V replica with a replica seed. I: replica with network mapping and re-IP to a second subnet, failover/undo failover. |
| 1.8 | 1 (05-01 → A) | 2 | F: given RPO/RTO tables for 5 workloads, choose backup vs replica vs CDP and build the cheapest compliant schedule. I: compare measured RTO of instant recovery vs replica failover on the same VM (vSphere CDP if a vSphere eval is available). |
| 1.9 | 2 (02-01, 04-01) | 1 + levels | Set 02-01 → F, 04-01 → I. A: SureBackup with a custom script test, application group with a DC, and a backup whose verification fails (corrupted guest service). |
| 1.10 | 3 (01-01, 02-01, 06-01) | levels only | Set 01-01 → F, 02-01 → I, 06-01 → A. No new lab needed. |
| 1.11 | 2 (04-01, 06-01) | 1 + levels | Set 04-01 → I, 06-01 → F. A: simulate an encryption attack (mass file rename with high entropy), detect it with inline/index scan, mark restore point, restore the last clean point with secure restore and the Incident API. |
| 1.12 | 1 (04-01 → I) | 2 | F: file-level restore and full VM restore only. A: application item restore with Veeam Explorer for SQL Server (point in time) and Exchange/AD, plus cross-platform restore (Instant Recovery to Hyper-V from an agent backup). |
| 1.13 | 0 | 3 | F: SQL Server log backup with application-aware processing. I: Veeam Plug-in for Oracle RMAN backing up Oracle XE to a VBR repository. A: restore an Oracle database with RMAN from a plug-in backup to another host. |
| 1.14 | 1 (06-01 → I) | 2 | F: global and job email notifications plus syslog forwarding. A: Veeam ONE alarms with automated remediation actions and a scheduled compliance report; troubleshoot a missing alarm. |
| 1.15 | 0 | 3 | F: install Enterprise Manager and add VBR01. I: self-service file restore for the help desk with restricted scope. A: password loss protection — recover an encrypted backup whose password was lost. |
| 1.16 | 1 (01-01 → F) | 2 | I: collect a log bundle, read job and agent logs, open a support-case package (no real case). A: multi-fault day — DNS, certificate and port faults across proxy, repository and mount server; use logs and the support KB to fix them. |

## Retired or changed objectives

- **VMCE v12 → VMCE+ (VBR v13).** Every Veeam module still has a "Legacy — VMCE v12" row (exam retired 2026-03-31).
  The architecture content is the same; v13 adds the Software Appliance and web UI (topic 1.3, not yet taught).
- **Content taught but not in the VBR v13 course objectives:**
  - Veeam ONE components, alarms and reports ([06](../../veeam/06-security-monitoring-and-automation/README.md)) and
    Veeam Recovery Orchestrator ([05](../../veeam/05-replication-and-disaster-recovery/README.md) section 8). Both belong
    to the other two VMCE+ courses, whose objectives are not public; they are kept and should be mapped once the
    objectives are published (add them as domains 2.0 and 3.0 of the registry).
  - PowerShell and REST API automation ([06](../../veeam/06-security-monitoring-and-automation/README.md)) — useful
    operations content, not a course objective.
  - Configuration backup and backup-server recovery ([06](../../veeam/06-security-monitoring-and-automation/README.md)) —
    implicitly part of 1.10/1.16, not an explicit objective.
- **Wording to watch:** objective 1.14 has a typo in the official source ("Describe how to monitoring…"); it was kept
  exactly as published.
