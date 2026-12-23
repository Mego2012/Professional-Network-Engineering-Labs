# Kaspersky Security Center Track

Centralised endpoint protection management with **Kaspersky Security Center (KSC)** and
**Kaspersky Endpoint Security for Windows (KES)** in the academy's `corp.example.com` lab network.

> **Versions (checked 2026-12-03):** KSC for Windows **15.1** (update 2, build 15.1.0.22239; update 3 is expected
> to add SQL Server 2025 support). **KSC Linux 16.x** (16.3) requires the matching Web Console 16. Confirm the current
> builds and system requirements on [support.kaspersky.com](https://support.kaspersky.com/).
>
> **Availability:** Kaspersky products are not sold in every country (for example, sales in the United States were
> banned from 2024). Check what applies to you before planning a deployment.
>
> **Training and certification:** Kaspersky offers official administration courses for KSC and KES through its
> training portal. This track does not replace them, and no course codes are quoted here.

> **بالعربية:** مسار عملي لإدارة حماية الأجهزة مركزياً باستخدام Kaspersky Security Center: تثبيت خادم الإدارة،
> واكتشاف الأجهزة ونشر Network Agent، والسياسات والمهام، ومكونات الحماية، والتحديثات والثغرات، والمراقبة والنسخ الاحتياطي.

## Modules and labs

| # | Module | Labs (F = Fundamentals · I = Intermediate · A = Advanced) |
|---|---|---|
| 01 | [Kaspersky Security Center Architecture and Deployment](01-architecture-and-deployment/README.md) | F: [01-01](01-architecture-and-deployment/labs/ksc-lab-01-01-administration-server-install/README.md) · I: [01-02](01-architecture-and-deployment/labs/ksc-lab-01-02-web-console-hierarchy-virtual-servers/README.md) · A: [01-03](01-architecture-and-deployment/labs/ksc-lab-01-03-ksc-linux-deployment-fault-hunt/README.md) |
| 02 | [Device Discovery and Network Agent Deployment](02-discovery-and-agent-deployment/README.md) | F: [02-01](02-discovery-and-agent-deployment/labs/ksc-lab-02-01-discovery-and-agent-push/README.md) · I: [02-02](02-discovery-and-agent-deployment/labs/ksc-lab-02-02-ip-discovery-tagging-linux-agents/README.md) · A: [02-03](02-discovery-and-agent-deployment/labs/ksc-lab-02-03-agent-connectivity-troubleshooting/README.md) |
| 03 | [Policies, Policy Profiles and Tasks](03-policies-tasks-and-profiles/README.md) | F: [03-01](03-policies-tasks-and-profiles/labs/ksc-lab-03-01-policy-profiles-and-tasks/README.md) · I: [03-02](03-policies-tasks-and-profiles/labs/ksc-lab-03-02-nested-policies-and-task-orchestration/README.md) · A: [03-03](03-policies-tasks-and-profiles/labs/ksc-lab-03-03-policy-conflict-troubleshooting/README.md) |
| 04 | [Kaspersky Endpoint Security for Windows Protection Components](04-endpoint-protection-components/README.md) | F: [04-01](04-endpoint-protection-components/labs/ksc-lab-04-01-kes-protection-components/README.md) · I: [04-02](04-endpoint-protection-components/labs/ksc-lab-04-02-web-device-app-control-rollout/README.md) · A: [04-03](04-endpoint-protection-components/labs/ksc-lab-04-03-encryption-and-detection-response/README.md) |
| 05 | [Updates, Vulnerabilities and Patch Management](05-updates-vulnerabilities-and-patches/README.md) | F: [05-01](05-updates-vulnerabilities-and-patches/labs/ksc-lab-05-01-update-repository-and-patching/README.md) · I: [05-02](05-updates-vulnerabilities-and-patches/labs/ksc-lab-05-02-branch-distribution-points-and-app-inventory/README.md) · A: [05-03](05-updates-vulnerabilities-and-patches/labs/ksc-lab-05-03-update-and-patch-troubleshooting/README.md) |
| 06 | [Monitoring, Reporting and Maintenance](06-monitoring-reporting-and-maintenance/README.md) | F: [06-01](06-monitoring-reporting-and-maintenance/labs/ksc-lab-06-01-backup-monitoring-and-siem/README.md) · I: [06-02](06-monitoring-reporting-and-maintenance/labs/ksc-lab-06-02-device-status-notifications-and-maintenance/README.md) · A: [06-03](06-monitoring-reporting-and-maintenance/labs/ksc-lab-06-03-disaster-recovery-and-incident-timeline/README.md) |

## Lab environment

- **Servers (10.0.100.0/24):** `KSC01` Administration Server (Windows Server 2022/2025 with a supported DBMS such as SQL Server Express)
  and `DC01` for `corp.example.com`.
- **Clients (10.0.10.0/24):** Windows 11, routed through `R1` (IOSv).
- **Runs in:** GNS3 ([dashboard](../docs/lab-platforms/gns3.md), Windows Server/11 templates required), Hyper-V or VMware.
- **Licence:** KES protection components need a licence (trial licences exist). The KSC Administration Server itself installs without one.
- **Scripts:** PowerShell scripts cover prerequisites, firewall rules, client readiness, Network Agent checks (`klnagchk`)
  and backups (`klbackup`, with the password typed at klbackup's own prompt). KSC has no official PowerShell module.
  Automation beyond that uses the KSC Open API / `klakaut`.

## Troubleshooting tickets

| Ticket | Problem |
|---|---|
| [TS-KSC-001](../troubleshooting/kaspersky/TS-KSC-001-devices-not-connecting-port-13000/README.md) | New and existing devices stop connecting to the KSC Administration Server |
| [TS-KSC-002](../troubleshooting/kaspersky/TS-KSC-002-remote-installation-fails-admin-share/README.md) | Remote installation of Network Agent fails on all HQ workstations |
| [TS-KSC-003](../troubleshooting/kaspersky/TS-KSC-003-policy-settings-not-applied/README.md) | USB storage block from the KES policy is not applied on Finance laptops |
| [TS-KSC-004](../troubleshooting/kaspersky/TS-KSC-004-update-task-fails-proxy/README.md) | Download updates to the Administration Server repository task fails after proxy migration |
| [TS-KSC-005](../troubleshooting/kaspersky/TS-KSC-005-sql-express-database-full/README.md) | KSC Administration Server errors and missing events - SQL Server Express database at 10 GB |

## Validation status

All labs and tickets are `static-review`. Default ports 13000, 14000, 13291, 13299, 8061 and the Network Agent
ports 15000/15001 were confirmed against the official 15.1 port table. Other details (utility switches, menu paths) are flagged in the modules to verify for your version.
Nothing has been run against a real KSC installation.

Back to the [academy home](../README.md) · Related: [Windows Server](../windows-server/README.md) ·
[Veeam Backup & Replication](../veeam/README.md)
