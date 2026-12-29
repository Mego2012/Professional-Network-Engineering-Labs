# Windows Server Administration Track (MCSA Legacy + Modern)

> **Certification status (checked 2026-11-28)**
> - **MCSA: Windows Server 2016** (exams 70-740, 70-741, 70-742) was **retired on 2021-01-31**.
>   This track keeps its learning scope because the skills are still used daily, and labels it *Legacy*.
> - **AZ-800 / AZ-801** (Windows Server Hybrid Administrator Associate) **retired on 2026-09-30**.
> - **AZ-802** replaces them. The certification is now called **Windows Server Administrator Associate**.
>   Confirm the current skills outline on [Microsoft Learn](https://learn.microsoft.com/en-us/credentials/certifications/windows-server-administrator-associate/).

Every module starts with a scope line (*Modern* or *Legacy*), and its Exam Mapping
section shows the legacy MCSA objective area next to the modern AZ-802 skill
area. Retired technology (e.g. DirectAccess) is explicitly marked, with the
current replacement (e.g. Always On VPN, Microsoft Entra Connect, Azure Update Manager).

**22 modules · 22 labs · PowerShell library: [scripts/](scripts/README.md)**

## Lab environment

- Platforms: [Hyper-V](../docs/lab-platforms/hyper-v.md), [VMware Workstation](../docs/lab-platforms/vmware-workstation.md), [VirtualBox](../docs/lab-platforms/virtualbox.md).
- OS: Windows Server 2022/2025 evaluation (180 days) and Windows 11 Enterprise evaluation.
- Standard domain: `corp.example.com` (NetBIOS `CORP`). Servers use `10.0.100.0/24`, clients `10.0.10.0/24`
  ([addressing standard](../docs/conventions/ADDRESSING-STANDARD.md)).
- Every lab script supports `-WhatIf`. Run it first, then for real. Snapshot VMs before fault injection.
- Scripts never accept plaintext passwords; they prompt with `Get-Credential` / `Read-Host -AsSecureString`.

## Modules and labs

### 1. Windows Server Fundamentals

| Module | Legacy MCSA | Labs |
|---|---|---|
| [Windows Server Installation and Deployment](01-fundamentals/01-installation-and-deployment/README.md) | 70-740 | [Server Core Deployment, Baseline and Remote Management](01-fundamentals/01-installation-and-deployment/labs/win-lab-01-01-server-core-deployment/README.md) |
| [PowerShell Administration](01-fundamentals/02-powershell-administration/README.md) | 70-740 / 70-742 | [PowerShell Remoting, JEA HelpDesk Endpoint and Audit Logging](01-fundamentals/02-powershell-administration/labs/win-lab-01-02-powershell-remoting-jea/README.md) |

### 2. Active Directory

| Module | Legacy MCSA | Labs |
|---|---|---|
| [Active Directory Domain Services Deployment](02-active-directory/01-adds-deployment/README.md) | 70-742 | [First Forest and Additional Domain Controller with PowerShell](02-active-directory/01-adds-deployment/labs/win-lab-02-01-first-domain-controller/README.md) |
| [OUs, Users, Groups and Service Accounts](02-active-directory/02-ous-users-and-groups/README.md) | 70-742 | [OU Design, Bulk Users, AGDLP Groups, Delegation, gMSA and Recycle Bin](02-active-directory/02-ous-users-and-groups/labs/win-lab-02-02-ou-delegation-gmsa/README.md) |
| [Group Policy](02-active-directory/03-group-policy/README.md) | 70-742 | [GPO Design - Central Store, Enforcement, Security and WMI Filtering, Loopback and Backup](02-active-directory/03-group-policy/labs/win-lab-02-03-gpo-design-and-filtering/README.md) |
| [FSMO Roles, Sites and Replication](02-active-directory/04-fsmo-and-replication/README.md) | 70-742 | [Sites, Subnets, Branch DC, FSMO Transfer and Seizure, Replication Health](02-active-directory/04-fsmo-and-replication/labs/win-lab-02-04-sites-fsmo-replication/README.md) |
| [Trusts and DNS Integration](02-active-directory/05-trusts-and-dns-integration/README.md) | 70-742 | [Cross-Forest DNS, Forest Trust with Selective Authentication and DNS Scavenging](02-active-directory/05-trusts-and-dns-integration/labs/win-lab-02-05-forest-trust-dns/README.md) |

### 3. Network Services

| Module | Legacy MCSA | Labs |
|---|---|---|
| [DNS Server on Windows Server](03-network-services/01-dns-server/README.md) | 70-741 | [DNS Zones, Secure Transfers, Conditional Forwarding and DNSSEC](03-network-services/01-dns-server/labs/win-lab-03-01-dns-zones-dnssec/README.md) |
| [DHCP and IPAM](03-network-services/02-dhcp-and-ipam/README.md) | 70-741 | [DHCP Failover with Cisco Relay and IPAM](03-network-services/02-dhcp-and-ipam/labs/win-lab-03-02-dhcp-failover/README.md) |
| [NPS (RADIUS) and Remote Access](03-network-services/03-nps-radius-and-remote-access/README.md) | 70-741 | [NPS as RADIUS for Cisco 802.1X and Device Administration](03-network-services/03-nps-radius-and-remote-access/labs/win-lab-03-03-nps-8021x-radius/README.md) |
| [Windows Defender Firewall with Advanced Security](03-network-services/04-windows-firewall/README.md) | 70-741 / 70-740 | [Firewall Baseline by GPO, IPsec-Secured Application Access and Logging](03-network-services/04-windows-firewall/labs/win-lab-03-04-firewall-gpo-ipsec/README.md) |

### 4. Infrastructure Services

| Module | Legacy MCSA | Labs |
|---|---|---|
| [File Storage and Permissions](04-infrastructure-services/01-file-storage-and-permissions/README.md) | 70-740 | [NTFS/Share Permissions, ABE, FSRM and Resilient Storage](04-infrastructure-services/01-file-storage-and-permissions/labs/win-lab-04-01-ntfs-fsrm-abe/README.md) |
| [DFS Namespaces and DFS Replication](04-infrastructure-services/02-dfs-namespaces-and-replication/README.md) | 70-740 / 70-741 | [Domain-Based DFS Namespace with DFS Replication](04-infrastructure-services/02-dfs-namespaces-and-replication/labs/win-lab-04-02-dfs-namespace-replication/README.md) |
| [iSCSI Storage](04-infrastructure-services/03-iscsi-storage/README.md) | 70-740 | [iSCSI Target Server, CHAP and MPIO](04-infrastructure-services/03-iscsi-storage/labs/win-lab-04-03-iscsi-mpio/README.md) |
| [Hyper-V](04-infrastructure-services/04-hyper-v/README.md) | 70-740 | [Nested Hyper-V: VLAN Switching, Live Migration and Replica](04-infrastructure-services/04-hyper-v/labs/win-lab-04-04-hyperv-vswitch-replica/README.md) |
| [Failover Clustering](04-infrastructure-services/05-failover-clustering/README.md) | 70-740 | [Two-Node File Server Cluster with Disk Witness and CAU](04-infrastructure-services/05-failover-clustering/labs/win-lab-04-05-failover-cluster-fs/README.md) |
| [Windows Server Backup and WSUS](04-infrastructure-services/06-backup-and-wsus/README.md) | 70-740 | [WSUS with GPO Targeting and Windows Server Backup](04-infrastructure-services/06-backup-and-wsus/labs/win-lab-04-06-wsus-and-backup/README.md) |

### 5. Security and Troubleshooting

| Module | Legacy MCSA | Labs |
|---|---|---|
| [Hardening and Security Policies](05-security-and-troubleshooting/01-hardening-and-security-policies/README.md) | 70-742/70-740 | [Security Baseline, SMB Hardening, Windows LAPS and Local Admin Audit](05-security-and-troubleshooting/01-hardening-and-security-policies/labs/win-lab-05-01-baseline-hardening-and-laps/README.md) |
| [Authentication and Kerberos](05-security-and-troubleshooting/02-authentication-and-kerberos/README.md) | 70-742/70-740 | [Kerberos SPNs, klist, Resource-Based Constrained Delegation and Protected Users](05-security-and-troubleshooting/02-authentication-and-kerberos/labs/win-lab-05-02-kerberos-spn-and-delegation/README.md) |
| [PKI and Certificates (AD CS)](05-security-and-troubleshooting/03-pki-and-certificates/README.md) | 70-742/70-740 | [Two-Tier AD CS Hierarchy with HTTP CDP/AIA, Templates and Auto-Enrollment](05-security-and-troubleshooting/03-pki-and-certificates/labs/win-lab-05-03-two-tier-pki/README.md) |
| [Auditing and Event Logs](05-security-and-troubleshooting/04-auditing-and-event-logs/README.md) | 70-742/70-740 | [Advanced Audit Policy, Lockout Investigation and Windows Event Forwarding](05-security-and-troubleshooting/04-auditing-and-event-logs/labs/win-lab-05-04-advanced-audit-and-wef/README.md) |
| [Backup and Disaster Recovery](05-security-and-troubleshooting/05-backup-and-disaster-recovery/README.md) | 70-742/70-740 | [AD System State Backup, Recycle Bin, Authoritative Restore in DSRM and DR Runbook](05-security-and-troubleshooting/05-backup-and-disaster-recovery/labs/win-lab-05-05-ad-backup-and-restore/README.md) |

### 6. Hybrid and Azure

Area overview: [06-hybrid-and-azure/README.md](06-hybrid-and-azure/README.md).

| Module | Legacy MCSA | Labs |
|---|---|---|
| [Hybrid Identity](06-hybrid-and-azure/01-hybrid-identity/README.md) | — (AZ-802 1.1.b, 1.1.e, 1.2.b) | [Azure DC Foundation](06-hybrid-and-azure/01-hybrid-identity/labs/win-lab-06-01-01-azure-dc-foundation/README.md) · [HQ to Azure DC Extension](06-hybrid-and-azure/01-hybrid-identity/labs/win-lab-06-01-02-hq-to-azure-dc-extension/README.md) · [Azure RODC and Site Fault Hunt](06-hybrid-and-azure/01-hybrid-identity/labs/win-lab-06-01-03-azure-rodc-and-site-fault-hunt/README.md) |
| [Azure Arc and Hybrid Management](06-hybrid-and-azure/02-azure-arc-and-hybrid-management/README.md) | — (AZ-802 2.1.a, 2.1.c, 2.1.d, 2.2) | [Arc Onboarding](06-hybrid-and-azure/02-azure-arc-and-hybrid-management/labs/win-lab-06-02-01-arc-onboarding-extensions-and-assessment/README.md) · [OpenSSH and RDP Basics](06-hybrid-and-azure/02-azure-arc-and-hybrid-management/labs/win-lab-06-02-02-openssh-and-remote-desktop-basics/README.md) · [First Runbook](06-hybrid-and-azure/02-azure-arc-and-hybrid-management/labs/win-lab-06-02-03-first-automation-runbook/README.md) · [Arc at Scale](06-hybrid-and-azure/02-azure-arc-and-hybrid-management/labs/win-lab-06-02-04-arc-at-scale-policy-and-patching/README.md) · [SSH over Arc and RDP Hardening](06-hybrid-and-azure/02-azure-arc-and-hybrid-management/labs/win-lab-06-02-05-ssh-over-arc-and-rdp-hardening/README.md) · [Hybrid Worker Operations](06-hybrid-and-azure/02-azure-arc-and-hybrid-management/labs/win-lab-06-02-06-hybrid-runbook-worker-operations/README.md) · [Arc and WAC Fault Hunt](06-hybrid-and-azure/02-azure-arc-and-hybrid-management/labs/win-lab-06-02-07-arc-and-wac-management-fault-hunt/README.md) · [Remote Access Fault Hunt](06-hybrid-and-azure/02-azure-arc-and-hybrid-management/labs/win-lab-06-02-08-remote-access-fault-hunt/README.md) · [Runbook Failure Investigation](06-hybrid-and-azure/02-azure-arc-and-hybrid-management/labs/win-lab-06-02-09-runbook-failure-investigation/README.md) |
| [Azure IaaS Virtual Machines](06-hybrid-and-azure/03-azure-iaas-vms/README.md) | — (AZ-802 3.2) | [Disks and Network Basics](06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-01-azure-vm-disks-network-basics/README.md) · [Availability, Bastion and JIT](06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-02-azure-availability-bastion-jit/README.md) · [VMSS Flex and Disk Performance](06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-03-azure-vmss-flex-disk-performance/README.md) · [Network and Secure Access](06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-04-azure-vm-network-secure-access/README.md) · [Recovery Fault Hunt](06-hybrid-and-azure/03-azure-iaas-vms/labs/win-lab-06-03-05-azure-vm-recovery-fault-hunt/README.md) |
| [Hybrid Networking](06-hybrid-and-azure/04-hybrid-networking/README.md) | — (AZ-802 4.1.d, 4.2.b) | [Private Resolver Basics](06-hybrid-and-azure/04-hybrid-networking/labs/win-lab-06-04-01-hybrid-dns-private-resolver-basics/README.md) · [RRAS S2S VPN and Hybrid DNS](06-hybrid-and-azure/04-hybrid-networking/labs/win-lab-06-04-02-rras-s2s-vpn-hybrid-dns/README.md) · [Hybrid DNS/IP Fault Hunt](06-hybrid-and-azure/04-hybrid-networking/labs/win-lab-06-04-03-hybrid-dns-ip-fault-hunt/README.md) |
| [Hybrid Storage and Files](06-hybrid-and-azure/05-hybrid-storage-and-files/README.md) | — (AZ-802 5.1, 5.2.d, 5.3.j, 5.3.k, 7.2.g) | [Azure File Share Basics](06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-01-azure-file-share-basics/README.md) · [Azure File Sync Deployment](06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-02-azure-file-sync-deployment/README.md) · [Identity-Based Azure Files Migration](06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-03-identity-based-azure-files-migration/README.md) · [DFS-R to File Sync Migration](06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-04-dfsr-to-file-sync-migration/README.md) · [Hybrid File Services Fault Hunt](06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-05-hybrid-file-services-fault-hunt/README.md) · [SMB over QUIC Deployment](06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-06-smb-over-quic-deployment/README.md) · [SMB over QUIC Fault Hunt](06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-07-smb-over-quic-fault-hunt/README.md) · [BitLocker Server Volumes](06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-08-bitlocker-server-volumes/README.md) · [Azure VM Disk Encryption](06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-09-azure-vm-disk-encryption/README.md) · [Encrypted Volume Recovery Hunt](06-hybrid-and-azure/05-hybrid-storage-and-files/labs/win-lab-06-05-10-encrypted-volume-recovery-hunt/README.md) |
| [Hybrid Security and Monitoring](06-hybrid-and-azure/06-hybrid-security-and-monitoring/README.md) | — (AZ-802 6.1.h, 6.2.b, 7.1.f–7.1.h, 7.2.f) | [Defender for Servers and Password Protection](06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-01-defender-for-servers-and-password-protection/README.md) · [AMA, DCR, Alerts and VM Insights](06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-02-ama-dcr-alerts-and-vm-insights/README.md) · [Hybrid Security Rollout Tickets](06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-03-hybrid-security-rollout-tickets/README.md) · [DCR Design and VM Insights Operations](06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-04-dcr-design-and-vm-insights-operations/README.md) · [Hybrid Security Fault Hunt](06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-05-hybrid-security-fault-hunt/README.md) · [Azure Monitoring Fault Hunt](06-hybrid-and-azure/06-hybrid-security-and-monitoring/labs/win-lab-06-06-06-azure-monitoring-fault-hunt/README.md) |

## PowerShell automation library

[`scripts/`](scripts/README.md) contains reusable, tested tooling: AD user creation and
bulk import, group management, DNS and DHCP configuration from data files, server
health checks, backup verification, event-log analysis and consolidated
infrastructure reporting, plus Pester tests that run in CI without AD.

## Validation status

All labs are `static-review`. In CI, every `.ps1` is parsed by the PowerShell
language parser and analyzed with PSScriptAnalyzer, and the library's Pester
tests run (see [validate.yml](../.github/workflows/validate.yml)). No script has
been executed against a real Windows Server in this repository's validation.

## Where it is applied

[Project 07 — Cisco + Microsoft integration](../projects/07-cisco-microsoft-integrated-infrastructure/README.md) ·
[Project 08 — AD enterprise deployment](../projects/08-active-directory-enterprise-deployment/README.md) ·
[Project 09 — Windows Server high availability](../projects/09-windows-server-high-availability/README.md) ·
[Windows troubleshooting tickets](../troubleshooting/README.md)
