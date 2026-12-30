# Veeam Backup & Replication Track

Backup, recovery and disaster recovery for the academy's Windows/Hyper-V infrastructure with
**Veeam Backup & Replication (VBR)**.

> **Versions and certification (checked 2026-12-03):** the current major version is **VBR v13**, released
> 2025-11-19 (13.1.x is current). v13 installs on Windows or ships as the Linux-based **Veeam Software Appliance**.
> The **VMCE (v12) exam retired on 2026-03-31**. Its successor **VMCE+** covers VBR v13, Veeam ONE and Veeam Recovery
> Orchestrator, and requires the official training courses. Modules mark VMCE+ topics and v12/v13 differences.
> Confirm current details on [veeam.com](https://www.veeam.com/) and the [Veeam Help Center](https://helpcenter.veeam.com/).
>
> **Free option:** Veeam Backup & Replication Community Edition is free for a small number of workloads
> (check the current limit on veeam.com). That is enough for every lab here.

> **بالعربية:** مسار عملي للنسخ الاحتياطي والاستعادة والتعافي من الكوارث باستخدام Veeam Backup & Replication:
> البنية والتثبيت، والمستودعات والحماية من التعديل (Immutability)، ومهام النسخ والـ Agents، والاستعادة والتحقق
> بـ SureBackup، والنسخ المتماثل (Replication) والتعافي، والأمان والمراقبة والأتمتة، ثم Veeam ONE للمراقبة والتقارير
> وVeeam Recovery Orchestrator لخطط التعافي المؤتمتة والمختبرة (الدورتان الثانية والثالثة في VMCE+).

## Modules and labs

| # | Module | Labs (level) |
|---|---|---|
| 01 | [Veeam Backup & Replication Architecture and Deployment](01-architecture-and-deployment/README.md) | [Deploy a Veeam Backup Server and Register a Hyper-V Host with Least Privilege](01-architecture-and-deployment/labs/vbr-lab-01-01-deploy-backup-server/README.md) (Fundamentals)<br>[Deploy the Veeam Software Appliance and Complete Its Initial Configuration](01-architecture-and-deployment/labs/vbr-lab-01-02-software-appliance-deployment/README.md) (Fundamentals)<br>[Operate the Veeam Appliances - Infrastructure Appliance Repository, Lockdown, Updates and Support Bundles](01-architecture-and-deployment/labs/vbr-lab-01-03-appliance-operations-and-support/README.md) (Intermediate)<br>[Backup Server Loss Drill - Rebuild the Software Appliance from an Encrypted Configuration Backup and Assess Windows-to-Appliance Migration](01-architecture-and-deployment/labs/vbr-lab-01-04-backup-server-loss-drill/README.md) (Advanced) |
| 02 | [Backup Repositories, Backup Chains and Immutability](02-repositories-and-immutability/README.md) | [Backup Chains, Fast Clone and a Measured 3-2-1-1-0 Baseline](02-repositories-and-immutability/labs/vbr-lab-02-02-backup-chains-and-3-2-1-1-0-baseline/README.md) (Fundamentals)<br>[Scale-Out Backup Repository with an Object Lock Capacity Tier on MinIO - Copy, Move, Immutability and a Deletion Attack](02-repositories-and-immutability/labs/vbr-lab-02-03-sobr-object-lock-capacity-tier/README.md) (Intermediate)<br>[Hardened Linux Repository with XFS Reflink, Single-Use Credentials and Immutability](02-repositories-and-immutability/labs/vbr-lab-02-01-hardened-linux-repository/README.md) (Advanced) |
| 03 | [Backup Jobs, Application-Aware Processing and Veeam Agents](03-backup-jobs-and-agents/README.md) | [Protect a Physical File Server - Veeam Agent for the Operating System and a File Backup Job for Its SMB Share](03-backup-jobs-and-agents/labs/vbr-lab-03-02-file-server-agent-and-file-share-backup/README.md) (Fundamentals)<br>[Veeam Plug-in for Oracle RMAN in Standalone Mode - Install, Configure, Back Up and Validate an Oracle Database](03-backup-jobs-and-agents/labs/vbr-lab-03-05-oracle-rman-plugin-standalone/README.md) (Fundamentals)<br>[Hyper-V VM Backup with Application-Aware Processing, Veeam Agent and Backup Copy](03-backup-jobs-and-agents/labs/vbr-lab-03-01-hyperv-and-agent-backup/README.md) (Intermediate)<br>[Unstructured Data at Scale - SMB and NFS Sources, File Versions, Archive to Object Storage, Secondary Copy and Restore Measurements](03-backup-jobs-and-agents/labs/vbr-lab-03-03-file-share-archive-copy-and-restore/README.md) (Intermediate)<br>[Managed Veeam Plug-ins - Protection Group Deployment, Application Backup Policy with Log Backups, Plug-in Backup Copy and Log RPO Measurement](03-backup-jobs-and-agents/labs/vbr-lab-03-06-managed-plugin-policy-and-backup-copy/README.md) (Intermediate)<br>[File Server Recovery Drill - Ransomware Rollback, Instant File Share Recovery and Bare-Metal Recovery of an Agent-Protected Server](03-backup-jobs-and-agents/labs/vbr-lab-03-04-agent-and-file-share-recovery-drill/README.md) (Advanced) |
| 04 | [Restore Operations and Recovery Verification](04-restore-and-recovery-verification/README.md) | [Restore Basics - Pick the Restore Type, Verify Backups with a Content Scan SureBackup Job and Delegate File Restores through Enterprise Manager](04-restore-and-recovery-verification/labs/vbr-lab-04-02-restore-basics-content-scan-and-enterprise-manager/README.md) (Fundamentals)<br>[Restore Operations, Secure Restore and SureBackup Verification on Hyper-V](04-restore-and-recovery-verification/labs/vbr-lab-04-01-restore-and-surebackup/README.md) (Intermediate)<br>[Oracle Recovery Drill - Point-in-Time Recovery of a PDB, Restore to a New Server from Veeam Plug-in Backups and Metadata Recovery on a Hardened Repository](04-restore-and-recovery-verification/labs/vbr-lab-04-03-oracle-recovery-drill/README.md) (Advanced) |
| 05 | [Replication, Failover and Disaster Recovery](05-replication-and-disaster-recovery/README.md) | [Replication Basics and Protection Tiers - Choose Backup, Replica or CDP per Workload, Replicate on One Site and Test Failover Safely](05-replication-and-disaster-recovery/labs/vbr-lab-05-02-replication-basics-and-protection-tiers/README.md) (Fundamentals)<br>[Two-Site Hyper-V Replication with Re-IP, Failover Plan, Failover and Failback](05-replication-and-disaster-recovery/labs/vbr-lab-05-01-hyperv-replication-failover/README.md) (Intermediate)<br>[DR Drill with Measured RPO and RTO - Planned Migration, Unplanned Site Loss, Failover Plan, DNS Cut-over, Failback and a Written CDP Decision](05-replication-and-disaster-recovery/labs/vbr-lab-05-03-dr-drill-rpo-rto/README.md) (Advanced) |
| 06 | [Security, Monitoring and Automation](06-security-monitoring-and-automation/README.md) | [Securing, Monitoring and Automating Veeam Backup & Replication](06-security-monitoring-and-automation/labs/vbr-lab-06-01-security-monitoring-automation/README.md) (Fundamentals)<br>[Enterprise Manager Operations and Veeam ONE Alerting - Password Loss Protection, Keyset Lifecycle, Roles, Audit Reports and Measured Alert Latency](06-security-monitoring-and-automation/labs/vbr-lab-06-02-enterprise-manager-keys-and-veeam-one-alerting/README.md) (Intermediate)<br>[Ransomware and Lost-Key Incident Drill - Malware Detection Triage, Backup Scans, Last Clean Point, Secure Restore and Enterprise Manager Key Recovery](06-security-monitoring-and-automation/labs/vbr-lab-06-03-ransomware-and-key-loss-incident-drill/README.md) (Advanced) |
| 07 | [Veeam ONE: Monitoring, Reporting and Business View (VMCE+ course 2)](07-veeam-one-monitoring-and-reporting/README.md) | [Deploy Veeam ONE v13 All-in-One: SQL Server and PostgreSQL, Connect VBR, Hyper-V and VB365, First Alarms, Dashboards and a Branded Report](07-veeam-one-monitoring-and-reporting/labs/vone-lab-07-01-deploy-and-connect/README.md) (Fundamentals)<br>[Veeam ONE Alarms, Business View and Dashboards: CSV Categorisation, Owner Routing, Suppression, Ticketing Script, Remediation and Shared Dashboards](07-veeam-one-monitoring-and-reporting/labs/vone-lab-07-02-alarms-business-view-and-dashboards/README.md) (Intermediate)<br>[Veeam ONE Custom Deployment and v12 → v13 Upgrade: Remote SQL Server and PostgreSQL, Evidence-Based Upgrade Validation, Intelligent Diagnostics, MFA, Deployment Projects and a Timed Fault Hunt](07-veeam-one-monitoring-and-reporting/labs/vone-lab-07-03-v13-upgrade-observability-and-capacity/README.md) (Advanced) |
| 08 | [Veeam Recovery Orchestrator: Orchestrated, Tested and Documented DR (VMCE+ course 3)](08-recovery-orchestrator/README.md) | [Deploy Veeam Recovery Orchestrator 13: Scopes, Roles, MFA, VBR Agent, Hyper-V Recovery Location and a First Restore Plan](08-recovery-orchestrator/labs/vro-lab-08-01-deploy-and-first-restore-plan/README.md) (Fundamentals)<br>[Multi-Tier Replica Plan with vSphere Tags, Ordered Recovery Groups, Verification Steps and a DataLab Test with a Domain Controller Lab Group](08-recovery-orchestrator/labs/vro-lab-08-02-multi-tier-replica-plan-and-datalab/README.md) (Intermediate)<br>[Orchestrated DR Drill: Custom Scripts, Scheduled Tests, Failover-Failback-Commit with Measured RTO and RPO, Report Templates and Clean Room](08-recovery-orchestrator/labs/vro-lab-08-03-dr-drill-custom-scripts-and-clean-room/README.md) (Advanced) |

## Lab environment

- **Servers (10.0.100.0/24, `corp.example.com`):** `VBR01` backup server (Windows Server 2022/2025), a Hyper-V host
  with test VMs, and `DC01`. Module 01 adds the Veeam Software/Infrastructure Appliances, module 02 an Ubuntu
  **hardened Linux repository** and MinIO object storage, module 03 file servers and Oracle Linux database servers
  (plug-ins), modules 04/06 Enterprise Manager and Veeam ONE, module 05 a DR site. Module 07 adds a dedicated
  Veeam ONE 13 server (`MON01`, remote SQL/PostgreSQL in the advanced lab); module 08 adds `VRO01` (Veeam Recovery
  Orchestrator 13, 10.0.100.66) and, for replica plans and DataLabs, a nested vSphere 8 lab (vCenter + 2 ESXi) -
  Orchestrator needs a VDP Premium evaluation or NFR licence; vSphere needs evaluation or VMUG Advantage licences.
- **Runs in:** GNS3 ([dashboard](../docs/lab-platforms/gns3.md); nested virtualization is needed for Hyper-V inside VMs),
  Hyper-V or VMware Workstation.
- **Scripts:** PowerShell with the `Veeam.Backup.PowerShell` module, plus a bash script for the hardened repository.
  Credentials and encryption passwords come only from secure prompts. Every script supports `-WhatIf`.
- The scripts use cmdlets from the [Veeam PowerShell Reference](https://helpcenter.veeam.com/docs/vbr/powershell/).
  The SureBackup, configuration-backup and job-schedule cmdlets were checked against it on 2026-12-03.

## Troubleshooting tickets

| Ticket | Problem |
|---|---|
| [TS-VBR-001](../troubleshooting/veeam/TS-VBR-001-repository-out-of-space-retention/README.md) | File server backup job fails: repository out of space despite 14-day retention |
| [TS-VBR-002](../troubleshooting/veeam/TS-VBR-002-application-aware-processing-vss-failure/README.md) | Application-aware processing fails on APP01 and FS01; SQL log keeps growing |
| [TS-VBR-003](../troubleshooting/veeam/TS-VBR-003-hardened-repo-forever-incremental/README.md) | Hardened repository fills up: retention cannot remove immutable restore points |
| [TS-VBR-004](../troubleshooting/veeam/TS-VBR-004-lost-encryption-password/README.md) | Rebuilt backup server cannot restore encrypted backups: password unknown |
| [TS-VBR-005](../troubleshooting/veeam/TS-VBR-005-replica-failover-wrong-ip/README.md) | DR test: replicas start at the DR site but nobody can reach them |
| [TS-VBR-006](../troubleshooting/veeam/TS-VBR-006-proxy-firewall-ports-blocked/README.md) | All Hyper-V backup jobs fail after server security baseline GPO was linked |

## Validation status

All labs and tickets are `static-review`. CI parses and analyses the PowerShell scripts and checks the bash
script with `bash -n` and ShellCheck. Nothing has been run against a real Veeam installation. Version-specific
details (REST API version, v13 web UI, Community Edition limits) are flagged in the modules for you to verify.

Back to the [academy home](../README.md) · Related: [Windows Server](../windows-server/README.md) ·
[Kaspersky Security Center](../kaspersky/README.md)
