# 04-04 — Hyper-V

**Scope:** Modern — Windows Server 2022/2025; AZ-802 skill area "Manage Hyper-V and guest virtual machines"; Legacy MCSA mapping: 70-740 (Implement Hyper-V).

> Hyper-V is current. Legacy notes: the free *Hyper-V Server* SKU ended with 2019; LBFO teaming
> for Hyper-V switches is deprecated in favour of **Switch Embedded Teaming (SET)**; generation 1
> VMs remain supported but new workloads should be generation 2. Windows Server 2025 adds GPU
> partitioning with live migration and larger VM limits.

## Learning Objectives

- Choose between external, internal and private virtual switches and configure VLAN tagging (access and trunk) for VMs and the management OS.
- Create generation 1 and generation 2 VMs, explain the differences (UEFI, Secure Boot, vTPM, boot devices) and configure dynamic memory and integration services.
- Use standard and production checkpoints correctly and know when not to use them.
- Enable nested virtualization for labs (processor extensions, MAC spoofing).
- Configure live migration (Kerberos constrained delegation vs CredSSP, migration networks, SMB/compression) and shared-nothing migration.
- Deploy Hyper-V Replica with planned/unplanned failover, test failover and reverse replication.

## Exam Mapping

| Track | Area | Notes |
|---|---|---|
| Legacy — MCSA 70-740 (retired 2021-01-31) | Implement Hyper-V: install, VM settings, storage, networking, nested virtualization; Hyper-V Replica and live migration (under high availability) | Historical mapping |
| Modern — AZ-802 *Windows Server Administrator Associate* | Manage Hyper-V and guest VMs: virtual switches, VM configuration, checkpoints, live migration, Hyper-V Replica, security (Shielded VMs/vTPM) | Confirm current objective wording on learn.microsoft.com |

## Key Concepts

### Virtual switches

| Type | Connects VMs to | Management OS access | Use |
|---|---|---|---|
| External | Physical NIC (and other VMs) | Optional (`-AllowManagementOS`) — creates a host vNIC | Production networks |
| Internal | Other VMs + host | Always (host vNIC) | Host-only labs, NAT (`New-NetNat`) |
| Private | Other VMs only | No | Isolated labs, cluster heartbeat |

The Hyper-V switch is a layer-2 learning switch with extensions (filtering, capture, forwarding — e.g. third-party firewalls). Port-level features: VLAN, bandwidth (QoS minimum/maximum), DHCP guard, router guard, port mirroring, MAC address spoofing, protected network (cluster).

**SET (Switch Embedded Teaming):** up to 8 identical NICs teamed inside the switch (`New-VMSwitch -NetAdapterName NIC1,NIC2 -EnableEmbeddedTeaming $true`), supports RDMA and is the only teaming option for SDN/Azure Local.

### VLAN tagging

| Mode | Command | Behaviour |
|---|---|---|
| Access | `Set-VMNetworkAdapterVlan -VMName VM1 -Access -VlanId 10` | Switch tags/untags VLAN 10 for the VM |
| Trunk | `Set-VMNetworkAdapterVlan -VMName HV01 -Trunk -AllowedVlanIdList 10,100,120 -NativeVlanId 0` | VM sees tagged frames (nested hypervisors, router VMs) |
| Untagged | `Set-VMNetworkAdapterVlan -VMName VM1 -Untagged` | No VLAN |
| Management OS | `Set-VMNetworkAdapterVlan -ManagementOS -VMNetworkAdapterName Mgmt -Access -VlanId 100` | Host vNIC tagging |

The physical switch port behind an external switch must be an 802.1Q trunk carrying those VLANs (Cisco: `switchport mode trunk`, `switchport trunk allowed vlan 10,100,120`).

### Generation 1 vs generation 2

| Feature | Gen 1 | Gen 2 |
|---|---|---|
| Firmware | BIOS | UEFI |
| Boot disk | IDE | SCSI (hot-add capable) |
| Secure Boot / vTPM | No | Yes (`Set-VMFirmware -EnableSecureBoot On`, `Enable-VMTPM`) |
| PXE | Legacy NIC | Synthetic NIC |
| Max boot volume | 2 TB (MBR) | 64 TB (GPT) |
| Guest OS | 32/64-bit, older OS | 64-bit Windows 8/2012+, modern Linux (Secure Boot template *MicrosoftUEFICertificateAuthority*) |
| Convertible | — | No (choose at creation) |

### Memory, processor and storage

- **Dynamic memory:** startup, minimum, maximum, buffer; not for some workloads (Exchange, some SQL configs). Runtime memory resize works for static memory on gen 2.
- **NUMA spanning**, processor compatibility mode (migration between CPU generations), **resource metering**.
- Disks: VHDX (up to 64 TB, 4 KB sectors, resilient) — fixed, dynamic, differencing; pass-through disks are legacy; shared VHDX → **VHD Set (.vhds)** for guest clusters.

### Checkpoints

| Type | Mechanism | Use |
|---|---|---|
| Production (default) | VSS (Windows) / file-system freeze (Linux) — application-consistent, no memory state | Supported for production workloads before changes |
| Standard | Saves memory and device state | Labs/dev; restoring rolls back time (danger for DCs pre-2012 and replicated apps) |

Checkpoints create AVHDX differencing disks; they are **not backups**. Deleting a checkpoint merges the AVHDX (online since 2012). Avoid long chains.

### Nested virtualization

Requirements: Intel VT-x (or AMD-V from Windows Server 2022/Windows 11), VM stopped, `Set-VMProcessor -ExposeVirtualizationExtensions $true`, static memory recommended, and for networking either **MAC address spoofing** on the outer vNIC or NAT inside. Ideal for labs: a single host runs a two-node Hyper-V cluster.

### Live migration

| Setting | Options |
|---|---|
| Authentication | **CredSSP** (must be signed in to the source host; simple) or **Kerberos** (works remotely; needs constrained delegation for `cifs` and `Microsoft Virtual System Migration Service` on each host computer object) |
| Performance | TCP/IP, **Compression** (default), **SMB** (SMB Direct/RDMA, SMB Multichannel) |
| Networks | Dedicated migration subnet (`Add-VMMigrationNetwork`), `UseAnyNetworkForMigration $false` |
| Types | Clustered live migration (CSV), **shared-nothing** (`Move-VM -IncludeStorage`), storage migration (`Move-VMStorage`), quick migration (save/restore) |

Hosts need the same processor vendor (use processor compatibility for different generations), matching virtual switch names, and to be in the same domain (or trusted).

### Hyper-V Replica

Asynchronous replication of VMs to a replica server (or **Replica Broker** for clusters) over HTTP (Kerberos, port 80) or HTTPS (certificates, port 443, for non-domain/cross-site). Frequency 30 s, 5 min or 15 min; up to 24 recovery points; app-consistent snapshots optional; extended replication to a third site.

```mermaid
flowchart LR
    subgraph P["HV01 (primary)"]
        VM["VM-WEB01<br/>running"]
    end
    subgraph R["HV02 (replica)"]
        RVM["VM-WEB01<br/>off, replica"]
    end
    VM -- "HRL log every 5 min<br/>HTTP 80 Kerberos" --> RVM
    RVM -. "Test failover → VM-WEB01 - Test<br/>(isolated network)" .-> T["Test VM"]
    RVM -. "Planned failover: primary shut down,<br/>Start-VMFailover -Prepared, reverse replication" .-> VM
```

| Failover type | Where | Data loss |
|---|---|---|
| Test | Replica (`Start-VMFailover -AsTest`) | None — creates a disposable copy |
| Planned | Primary (`Start-VMFailover -Prepared`, VM off) then replica | None |
| Unplanned | Replica (`Start-VMFailover`, then `Complete-VMFailover`) | Since last replication |

## Configuration Reference

```powershell
Install-WindowsFeature -Name Hyper-V -IncludeManagementTools -Restart

# Switches
New-VMSwitch -Name 'VM-EXT' -NetAdapterName 'Ethernet' -AllowManagementOS $true
Set-VMNetworkAdapterVlan -ManagementOS -VMNetworkAdapterName 'VM-EXT' -Access -VlanId 100
New-VMSwitch -Name 'LAB-INTERNAL' -SwitchType Internal
New-VMSwitch -Name 'LAB-PRIVATE' -SwitchType Private
New-VMSwitch -Name 'SET-EXT' -NetAdapterName 'NIC1','NIC2' -EnableEmbeddedTeaming $true -AllowManagementOS $false

# Generation 2 VM with Secure Boot and vTPM
New-VM -Name 'VM-WEB01' -Generation 2 -MemoryStartupBytes 2GB -NewVHDPath 'D:\VMs\VM-WEB01.vhdx' `
    -NewVHDSizeBytes 60GB -SwitchName 'VM-EXT' -Path 'D:\VMs'
Set-VMFirmware -VMName 'VM-WEB01' -EnableSecureBoot On -SecureBootTemplate 'MicrosoftWindows'
Set-VMKeyProtector -VMName 'VM-WEB01' -NewLocalKeyProtector; Enable-VMTPM -VMName 'VM-WEB01'
Set-VMMemory -VMName 'VM-WEB01' -DynamicMemoryEnabled $true -MinimumBytes 1GB -MaximumBytes 4GB -Buffer 20
Set-VMNetworkAdapterVlan -VMName 'VM-WEB01' -Access -VlanId 10
Set-VM -Name 'VM-WEB01' -CheckpointType Production -AutomaticStopAction ShutDown

# Checkpoints
Checkpoint-VM -Name 'VM-WEB01' -SnapshotName 'Before-IIS-config'
Restore-VMCheckpoint -VMName 'VM-WEB01' -Name 'Before-IIS-config' -Confirm:$false
Remove-VMCheckpoint -VMName 'VM-WEB01' -Name 'Before-IIS-config'

# Nested virtualization (outer host, VM off)
Set-VMProcessor -VMName 'HV01' -ExposeVirtualizationExtensions $true
Set-VMMemory -VMName 'HV01' -DynamicMemoryEnabled $false -StartupBytes 8GB
Set-VMNetworkAdapter -VMName 'HV01' -MacAddressSpoofing On

# Live migration with Kerberos
Enable-VMMigration
Set-VMHost -VirtualMachineMigrationAuthenticationType Kerberos -VirtualMachineMigrationPerformanceOption Compression `
    -UseAnyNetworkForMigration $false -MaximumVirtualMachineMigrations 2
Add-VMMigrationNetwork 10.0.120.0/24
Move-VM -Name 'VM-WEB01' -DestinationHost 'HV02' -IncludeStorage -DestinationStoragePath 'D:\VMs\VM-WEB01'

# Hyper-V Replica (replica server side, then primary)
Set-VMReplicationServer -ReplicationEnabled $true -AllowedAuthenticationType Kerberos `
    -ReplicationAllowedFromAnyServer $true -DefaultStorageLocation 'D:\Replica'
Enable-NetFirewallRule -DisplayName 'Hyper-V Replica HTTP Listener (TCP-In)'
Enable-VMReplication -VMName 'VM-WEB01' -ReplicaServerName 'HV02.corp.example.com' -ReplicaServerPort 80 `
    -AuthenticationType Kerberos -ReplicationFrequencySec 300 -RecoveryHistory 4
Start-VMInitialReplication -VMName 'VM-WEB01'
```

## Verification Commands

| Command | Look for |
|---|---|
| `Get-VMSwitch` | SwitchType, NetAdapterInterfaceDescription, EmbeddedTeamingEnabled |
| `Get-VMNetworkAdapterVlan -VMName *` / `-ManagementOS` | OperationMode Access/Trunk, VLAN IDs |
| `Get-VM \| ft Name,State,Generation,CheckpointType,Version` | Generation 2, configuration version |
| `Get-VMFirmware VM-WEB01` | SecureBoot On, template |
| `Get-VMProcessor HV01 \| fl ExposeVirtualizationExtensions` | True |
| `Get-VMSnapshot -VMName VM-WEB01` | Checkpoint tree |
| `Get-VMHost \| fl VirtualMachineMigration*, UseAnyNetworkForMigration`; `Get-VMMigrationNetwork` | Migration enabled, Kerberos, dedicated subnet |
| `Get-VMReplication`, `Measure-VMReplication` | State Replicating, Health Normal, LastReplicationTime |
| `Get-WinEvent -LogName Microsoft-Windows-Hyper-V-VMMS-Admin -MaxEvents 20` | Migration/replica errors |

## Troubleshooting

| Symptom | Likely cause | Diagnostic |
|---|---|---|
| VM has no network although switch is external | VLAN ID mismatch with physical trunk, wrong switch, access VLAN not allowed upstream | `Get-VMNetworkAdapterVlan`, upstream `show interfaces trunk` |
| Nested VMs get no network | MAC spoofing off on outer vNIC | `Get-VMNetworkAdapter HV01 \| fl MacAddressSpoofing` |
| "Hyper-V cannot be installed: virtualization support is disabled" inside a VM | Extensions not exposed / VM was running / dynamic memory | `Get-VMProcessor` |
| Live migration fails "no credentials are available in the security package" (0x8009030E) | Kerberos selected but constrained delegation missing, or CredSSP used remotely | Computer object Delegation tab |
| Live migration fails processor compatibility | Different CPU generations | `Set-VMProcessor -CompatibilityForMigrationEnabled $true` (VM off) |
| Replica stuck in "Critical/Resynchronization required" | Network outage longer than log capacity; replica server firewall | `Measure-VMReplication`, `Resume-VMReplication -Resynchronize` |
| Gen 2 Linux VM won't boot | Secure Boot template | `Set-VMFirmware -SecureBootTemplate MicrosoftUEFICertificateAuthority` |

## Knowledge Check

**Q1.** Which switch type lets VMs talk to each other and the host, but not the physical network?

<details><summary>Answer</summary>

Internal. Private excludes the host; external includes the physical network.

</details>

**Q2.** A nested hypervisor VM must carry VMs in VLANs 10 and 100. How do you configure its vNIC on the outer host?

<details><summary>Answer</summary>

Trunk mode: `Set-VMNetworkAdapterVlan -VMName HV01 -Trunk -AllowedVlanIdList 10,100 -NativeVlanId 0`, plus `-MacAddressSpoofing On` so frames from nested VMs' MACs are forwarded.

</details>

**Q3.** Name three features available only to generation 2 VMs.

<details><summary>Answer</summary>

UEFI Secure Boot, vTPM (and Shielded VMs), SCSI boot with hot-add of SCSI disks, PXE boot with the synthetic adapter, GPT boot disks > 2 TB.

</details>

**Q4.** Why is a production checkpoint preferred to a standard checkpoint?

<details><summary>Answer</summary>

It uses VSS inside the guest to create an application-consistent point without saving memory state, so restoring does not revive stale in-memory application/network state. Standard checkpoints capture memory and can cause issues for distributed applications.

</details>

**Q5.** What must be configured on AD computer objects to use Kerberos for live migration initiated remotely?

<details><summary>Answer</summary>

Constrained delegation on each host's computer object to the other hosts for the services `cifs` and `Microsoft Virtual System Migration Service`, with "Use Kerberos only".

</details>

**Q6.** What is the difference between a planned and an unplanned Hyper-V Replica failover?

<details><summary>Answer</summary>

Planned failover is started on the primary with the VM shut down; it sends the remaining changes, so there is no data loss, and replication can be reversed. Unplanned failover is started on the replica when the primary is unavailable; changes since the last replication cycle are lost.

</details>

**Q7.** What does a test failover create?

<details><summary>Answer</summary>

A new VM named `<VM> - Test` from a chosen recovery point, attached to a configurable (ideally isolated) network, while replication continues. Stop it with `Stop-VMFailover`.

</details>

**Q8.** Why use SET rather than LBFO teaming for a new Hyper-V host?

<details><summary>Answer</summary>

LBFO-based Hyper-V switches are deprecated; SET is integrated in the virtual switch, supports RDMA/SMB Direct, and is required for SDN and Azure Local.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-04-04-02-hyperv-vm-management-basics](labs/win-lab-04-04-02-hyperv-vm-management-basics/README.md) | Fundamentals | Nested host, external/internal/private switches, differencing VHDX, dynamic memory, integration services, Enhanced Session, PowerShell Direct, checkpoints, export/import |
| [win-lab-04-04-03-hyperv-set-teaming-and-qos](labs/win-lab-04-04-03-hyperv-set-teaming-and-qos/README.md) | Intermediate | Converged SET switch with tagged host vNICs, bandwidth weights and affinity; VM adapter policy (VLAN, guards, ACLs, caps), in-guest NIC teaming, metering and IOPS limits |
| [win-lab-04-04-hyperv-vswitch-replica](labs/win-lab-04-04-hyperv-vswitch-replica/README.md) | Advanced | Two nested hosts: trunked vNICs, Kerberos shared-nothing live migration, Hyper-V Replica test/planned/reverse failover and multi-fault troubleshooting |

Related: [Failover clustering](../05-failover-clustering/README.md), [backup and DR](../../05-security-and-troubleshooting/05-backup-and-disaster-recovery/README.md).

### References

- Microsoft Learn — Hyper-V on Windows Server: <https://learn.microsoft.com/windows-server/virtualization/hyper-v/hyper-v-on-windows-server>
- Microsoft Learn — Nested virtualization: <https://learn.microsoft.com/virtualization/hyper-v-on-windows/user-guide/nested-virtualization>
- Microsoft Learn — Set up hosts for live migration without failover clustering: <https://learn.microsoft.com/windows-server/virtualization/hyper-v/deploy/set-up-hosts-for-live-migration-without-failover-clustering>
- Microsoft Learn — Hyper-V PowerShell module: <https://learn.microsoft.com/powershell/module/hyper-v/>

## ملخص بالعربية

يوفر Hyper-V ثلاثة أنواع من المحوّلات الافتراضية: **External** يربط الأجهزة الافتراضية بالشبكة الفعلية، و**Internal** بين الأجهزة الافتراضية والمضيف، و**Private** بين الأجهزة الافتراضية فقط. يمكن وضع منفذ الجهاز الافتراضي في وضع **Access** لـ VLAN واحدة أو **Trunk** لعدة VLANs، ويجب أن يكون منفذ المحوّل الفعلي trunk.

أجهزة **Generation 2** تستخدم UEFI وتدعم Secure Boot وvTPM والإقلاع من SCSI، ويُختار الجيل عند الإنشاء فقط. **Production checkpoints** تستخدم VSS وهي مناسبة قبل التغييرات، لكنها ليست نسخاً احتياطية.

**Nested virtualization** يتطلب `ExposeVirtualizationExtensions` وتفعيل MAC spoofing. **Live migration** ينقل الأجهزة دون توقف ويتطلب CredSSP أو Kerberos مع constrained delegation. **Hyper-V Replica** ينسخ الأجهزة بشكل غير متزامن إلى خادم آخر ويدعم test failover وplanned failover (بدون فقدان بيانات) وunplanned failover.
