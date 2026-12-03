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
> بـ SureBackup، والنسخ المتماثل (Replication) والتعافي، والأمان والمراقبة والأتمتة.

## Modules and labs

| # | Module | Lab |
|---|---|---|
| 01 | [Veeam Backup & Replication Architecture and Deployment](01-architecture-and-deployment/README.md) | [Deploy a Veeam Backup Server and Register a Hyper-V Host with Least Privilege](01-architecture-and-deployment/labs/vbr-lab-01-01-deploy-backup-server/README.md) |
| 02 | [Backup Repositories, Backup Chains and Immutability](02-repositories-and-immutability/README.md) | [Hardened Linux Repository with XFS Reflink, Single-Use Credentials and Immutability](02-repositories-and-immutability/labs/vbr-lab-02-01-hardened-linux-repository/README.md) |
| 03 | [Backup Jobs, Application-Aware Processing and Veeam Agents](03-backup-jobs-and-agents/README.md) | [Hyper-V VM Backup with Application-Aware Processing, Veeam Agent and Backup Copy](03-backup-jobs-and-agents/labs/vbr-lab-03-01-hyperv-and-agent-backup/README.md) |
| 04 | [Restore Operations and Recovery Verification](04-restore-and-recovery-verification/README.md) | [Restore Operations, Secure Restore and SureBackup Verification on Hyper-V](04-restore-and-recovery-verification/labs/vbr-lab-04-01-restore-and-surebackup/README.md) |
| 05 | [Replication, Failover and Disaster Recovery](05-replication-and-disaster-recovery/README.md) | [Two-Site Hyper-V Replication with Re-IP, Failover Plan, Failover and Failback](05-replication-and-disaster-recovery/labs/vbr-lab-05-01-hyperv-replication-failover/README.md) |
| 06 | [Security, Monitoring and Automation](06-security-monitoring-and-automation/README.md) | [Securing, Monitoring and Automating Veeam Backup & Replication](06-security-monitoring-and-automation/labs/vbr-lab-06-01-security-monitoring-automation/README.md) |

## Lab environment

- **Servers (10.0.100.0/24, `corp.example.com`):** `VBR01` backup server (Windows Server 2022/2025), a Hyper-V host
  with test VMs, and `DC01`. Module 02 adds an Ubuntu **hardened Linux repository**, module 05 a DR site.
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
