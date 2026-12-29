# Area 06 — Hybrid and Azure (AZ-802)

**Scope:** Modern — Windows Server 2022/2025 running on-premises, in Microsoft Azure, or both, managed with Azure services.
This area covers the hybrid half of the AZ-802 *Windows Server Hybrid Administrator* skills outline; the on-premises
foundations it builds on live in areas [01](../01-fundamentals/01-installation-and-deployment/README.md) to
[05](../05-security-and-troubleshooting/01-hardening-and-security-policies/README.md) of this track. There is no legacy MCSA
equivalent for most of this content.

> **Cost warning.** Labs in this area use **your own Azure subscription** (free account or pay-as-you-go). Each lab lists
> its cost drivers, uses the smallest suitable SKUs, tags resources with the lab ID and deletes its resource group in
> section *14. Cleanup and Reset*. Azure Arc labs connect **local** Hyper-V/VirtualBox VMs — Arc is not supported on Azure VMs.
> Check the [Azure pricing calculator](https://azure.microsoft.com/pricing/calculator/) before you start.

## Modules

| # | Module | AZ-802 objectives | Labs (F / I / A) |
|---|---|---|---|
| 06-01 | [Hybrid Identity — DCs in Azure, Entra Connect/Cloud Sync](01-hybrid-identity/README.md) | 1.1.b, 1.1.c, 1.1.d, 1.1.e, 1.2.b (Entra Connect/Cloud Sync as supplementary) | 1 / 1 / 1 |
| 06-02 | [Azure Arc and Hybrid Management — WAC, OpenSSH, RDP, Arc, Machine Configuration, extensions, Update Manager, Automation](02-azure-arc-and-hybrid-management/README.md) | 2.1.a, 2.1.c, 2.1.d, 2.2.a–2.2.e | 3 / 3 / 3 |
| 06-03 | [Windows Server VMs in Azure — disks, capacity, availability, secure access](03-azure-iaas-vms/README.md) | 3.2.a–3.2.e | 2 / 2 / 1 |
| 06-04 | [Hybrid Networking — address planning, site-to-site, hybrid DNS](04-hybrid-networking/README.md) | 4.1.d, 4.2.b | 1 / 1 / 1 |
| 06-05 | [Hybrid Storage and Files — Azure Files, File Sync, SMB over QUIC, encryption](05-hybrid-storage-and-files/README.md) | 5.1, 5.2.d, 5.3.j, 5.3.k, 7.2.g | 4 / 3 / 3 |
| 06-06 | Hybrid Security and Monitoring — Defender for Cloud, Azure Monitor, Sentinel, backup and site recovery (planned) | (to be mapped) | planned |

Objective IDs are those of this repository's registry (`certifications/az-802.yaml`); confirm the current outline on
[Microsoft Learn](https://learn.microsoft.com/credentials/certifications/resources/study-guides/az-802).

## Suggested order

```mermaid
flowchart LR
    A["Areas 01-05<br/>on-premises foundations"] --> B["06-04 Hybrid networking<br/>(connectivity + DNS)"]
    B --> C["06-01 Hybrid identity<br/>(DCs in Azure, sync)"]
    A --> D["06-02 Arc and hybrid management<br/>(no VPN needed)"]
    B --> E["06-03 Azure IaaS VMs"]
    C --> F["06-05 Hybrid storage and files"]
    E --> F
    D --> G["06-06 Security and monitoring"]
    F --> G
```

06-02 can be started right after the on-premises areas: Azure Arc needs only outbound HTTPS from a local VM.

## Shared lab conventions

| Topic | Convention |
|---|---|
| Resource groups | `rg-lab-<topic>` per lab, deleted in cleanup; tags `Lab`, `Owner`, `Expires` |
| Address space | On-premises `10.0.0.0/16` (servers `10.0.100.0/24`), Azure VNets `10.50.0.0/16` and up — no overlap |
| Domain | `corp.example.com`; tenant and subscription IDs shown as `00000000-0000-0000-0000-000000000000` |
| Secrets | `Get-Credential`, `Read-Host -AsSecureString`, Key Vault or managed identities — never in files |
| Validation | Static review unless stated otherwise; outputs are representative |

## ملخص بالعربية

يغطي هذا القسم الجانب الهجين من AZ-802: الهوية الهجينة ووحدات التحكم بالمجال في Azure، وإدارة الخوادم المحلية من Azure عبر
Azure Arc وWindows Admin Center وOpenSSH وRDP وMachine Configuration والامتدادات وAzure Update Manager وAzure Automation،
ثم الأجهزة الافتراضية في Azure والشبكات الهجينة والتخزين الهجين، وأخيراً الأمان والمراقبة. كل المختبرات تستخدم اشتراكك
الخاص بأصغر الأحجام، وتوسم الموارد، وتحذف مجموعة الموارد في خطوة التنظيف.
