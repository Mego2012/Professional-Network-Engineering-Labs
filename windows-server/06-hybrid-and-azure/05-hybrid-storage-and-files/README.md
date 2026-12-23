# 06-05 — Hybrid Storage and Files: Azure Files, Azure File Sync, SMB over QUIC and Volume Encryption

**Scope:** Modern — Windows Server 2025 (2022 where stated) with Microsoft Azure; AZ-802 domain 5.0
*Manage storage and file services* (objective 5.1 Azure Files, SMB over QUIC from 5.2, BitLocker and
encrypted-volume recovery from 5.3) and 7.2.g *Troubleshoot disk encryption issues*. There is no legacy
MCSA equivalent: Azure Files and Azure File Sync never appeared in 70-740/741/742.

> **Cost warning.** Labs in this module create real Azure resources in **your own subscription** (free
> account or pay-as-you-go). Every lab lists its cost drivers, uses the smallest SKUs, tags resources
> with `lab=<lab-id>` and deletes its resource group in *14. Cleanup and Reset*. Prices change: check the
> [Azure pricing calculator](https://azure.microsoft.com/pricing/calculator/) before you start.

## Learning Objectives

After this module you can:

- Choose a storage account kind, redundancy, billing model and access tier for an Azure file share, create shares, snapshots and soft delete, and mount a share over SMB 3.x (5.1.a).
- Control access with storage account keys, identity-based authentication (AD DS, Microsoft Entra Kerberos), share-level Azure RBAC roles and Windows ACLs (5.1.b).
- Deploy Azure File Sync: Storage Sync Service, registered servers, sync groups, cloud and server endpoints, cloud tiering policies (5.1.c), and monitor it with metrics, alerts, events and the per-item error report (5.1.d).
- Plan and execute a DFS Replication to Azure File Sync migration that keeps the DFS namespace (5.1.e), and migrate Windows file shares to Azure Files with Robocopy, Azure File Sync or Storage Migration Service (5.1.f).
- Configure **SMB over QUIC** on Windows Server 2025, including certificate mapping, client access control and KDC proxy (5.2.d).
- Protect server volumes with **BitLocker**, escrow and rotate recovery information, recover locked or damaged volumes (5.3.j, 5.3.k), and troubleshoot encryption on-premises and on Azure VMs (encryption at host, Azure Disk Encryption) (7.2.g).

## Exam Mapping

| Track | Exam | Objective | Coverage in this module |
|---|---|---|---|
| **Modern** | AZ-802 Windows Server Administrator Associate | 5.1.a–5.1.f Configure and manage Azure Files | Storage accounts, shares, permissions, Azure File Sync, monitoring, DFS-R and file-share migration |
| **Modern** | AZ-802 | 5.2.d Configure SMB over QUIC | Server and client configuration, certificates, client access control, KDC proxy |
| **Modern** | AZ-802 | 5.3.j Manage BitLocker; 5.3.k Manage and recover encrypted volumes | Protectors, escrow to AD DS, Network Unlock awareness, recovery, `repair-bde` |
| **Modern** | AZ-802 | 7.2.g Troubleshoot disk encryption issues | BitLocker recovery causes, AD escrow gaps, encryption at host, ADE extension failures |
| **Legacy** | 70-740 (retired 2021-01-31) | Implement storage solutions | BitLocker only; Azure topics are new in AZ-800/AZ-802 |

Related on-premises theory: [04-01 File Storage and Permissions](../../04-infrastructure-services/01-file-storage-and-permissions/README.md)
(shares, NTFS, SMB hardening), [04-02 DFS Namespaces and Replication](../../04-infrastructure-services/02-dfs-namespaces-and-replication/README.md),
[05-03 PKI and Certificates](../../05-security-and-troubleshooting/03-pki-and-certificates/README.md) (SMB over QUIC certificates).

## Key Concepts

### 1. Azure Files building blocks (5.1.a)

An **Azure file share** is a fully managed SMB 3.x (Windows, Linux, macOS) or NFS 4.1 (Linux, SSD only)
share reached at `\\<account>.file.core.windows.net\<share>`. In the classic model the share lives in a
**storage account** whose settings (redundancy, network, encryption, authentication) apply to all its shares.

| Decision | Options | Guidance |
|---|---|---|
| Account kind | `StorageV2` (standard, HDD) · `FileStorage` (premium, SSD) | SSD for latency-sensitive loads (FSLogix, databases, NFS); HDD for departmental shares |
| Billing | Pay-as-you-go (HDD: pay for used GiB + transactions) · Provisioned v1 (SSD) · Provisioned v2 (choose GiB, IOPS and throughput separately) | Provisioned billing charges for what you reserve, not what you use |
| Access tier (pay-as-you-go HDD) | Transaction optimized · Hot · Cool | Same hardware, different price split between storage and transactions; start a bulk migration in *Transaction optimized*, then move to Hot/Cool |
| Redundancy | LRS · ZRS · GRS · GZRS | SSD shares support LRS/ZRS only; Azure Files has no read access to the secondary region |
| Size limits | File 4 TiB; share 100 TiB (pay-as-you-go, SSD v1) or 256 TiB (provisioned v2) | Older accounts may need *large file shares* enabled (irreversible) to exceed 5 TiB |

**Data protection:** *share snapshots* (read-only, incremental, up to 200 per share, visible as
*Previous Versions*), *soft delete* for whole shares (1–365 days, on by default for new accounts) and
**Azure Backup** (scheduled snapshots, retention, delete lock). Soft delete protects against deleting the
share; a snapshot restores an individual file.

**Network:** SMB uses **TCP 445**, often blocked by ISPs. Options: site-to-site VPN or ExpressRoute
plus a **private endpoint** (private IP in a VNet, DNS zone `privatelink.file.core.windows.net`), the
storage firewall (VNet service endpoints, IP rules), or Azure File Sync, which only needs HTTPS 443.
*Secure transfer required* (default on) forces SMB 3.x with encryption and HTTPS for REST.

### 2. Permissions for Azure file shares (5.1.b)

Access is checked in two layers, exactly like an on-premises share:

| Layer | Mechanism | Notes |
|---|---|---|
| Share level | Azure RBAC roles on the share (or a **default share-level permission** for all authenticated identities) | *Storage File Data SMB Share Reader*, *Contributor*, *Elevated Contributor* (can change ACLs), and *Storage File Data SMB Admin* |
| Directory/file level | Windows ACLs (NTFS-style DACLs) stored in the share | Set with `icacls` or Explorer after mounting with a role that can change ACLs (or once with the account key) |

Identity sources for SMB (one per account): **on-premises AD DS** (account joined to the domain with
the `AzFilesHybrid` module `Join-AzStorageAccount`, identities synchronised to Entra ID with Entra Connect),
**Microsoft Entra Domain Services**, or **Microsoft Entra Kerberos** (hybrid identities; cloud-only
identity support is limited — check the current documentation). The **storage account key** bypasses
identity and ACLs (superuser): keep it for break-glass and initial ACL work; *Storage File Data Privileged
Reader/Contributor* apply to REST/OAuth access, not SMB.

```mermaid
flowchart LR
    U["CORP\\alice (synced to Entra ID)"] -- "Kerberos ticket for cifs/stcorp.file.core.windows.net" --> SA["Storage account<br/>AD DS identity source"]
    SA --> L1{"Share level:<br/>RBAC role or default permission?"}
    L1 -- "no role" --> D1["Access denied"]
    L1 -- "SMB Share Contributor" --> L2{"Windows ACL on folder?"}
    L2 -- "allowed" --> OK["Read/write"]
    L2 -- "denied" --> D2["Access denied"]
```

### 3. Azure File Sync (5.1.c)

Azure File Sync turns an Azure file share into the authoritative copy and Windows Servers into caches.

| Component | Rule |
|---|---|
| Storage Sync Service | Top-level Azure resource; a server registers with **exactly one** service |
| Sync group | One **cloud endpoint** (one Azure file share) + one or more **server endpoints** |
| Server endpoint | A path on a registered server: NTFS, directly attached volume (local disk, VHDX, iSCSI LUN); no ReFS, no mapped drives, no CSV; no overlapping paths; at most one per server per sync group |
| Agent | `FileSyncSvc` + filter driver `StorageSync.sys`; Windows Server 2016–2025, Core or Desktop; agent versions expire and must be updated |
| Transport | Outbound **HTTPS 443** only (proxy supported); private endpoints for the Storage Sync Service and the storage account are supported |

**Cloud tiering** (per server endpoint, never on the system volume) replaces cold files with reparse
points (attribute *Offline*, `O` in Explorer) and recalls them on access. The **volume free space policy**
(applies to the whole volume; highest value wins when several endpoints share a volume) has priority over
the **date policy**. Initial sync choices: *initial upload* (merge, or server authoritative) for the first
endpoint; *initial download* (namespace first, namespace only, or avoid tiered files) for later endpoints —
"namespace first" gives fast branch disaster recovery. Changes written directly to the Azure share are
found by the **change detection job** every 24 hours, or immediately with `Invoke-AzStorageSyncChangeDetection`.

### 4. Monitoring Azure File Sync (5.1.d)

| Source | What it shows |
|---|---|
| Azure portal: *Storage Sync Service > Sync groups* | Endpoint health, last sync, files not syncing, cloud tiering status |
| Azure Monitor metrics (namespace `Microsoft.StorageSync/storageSyncServices`) | *Server online status* (heartbeat), *Sync session result*, *Files not syncing*, *Bytes synced*, *Cloud tiering recall size*, *Cloud tiering cache hit rate* — usable in metric alerts |
| Server event log `Applications and Services Logs\Microsoft\FileSync\Agent\Telemetry` | **9102** sync session completed (per direction, with error counts), **9302** sync progress, **9121** per-item error, **9301** sync session start |
| Per-item errors | `Debug-StorageSyncServer -FileSyncErrorsReport` or `FileSyncErrorsReport.ps1` in the agent folder |
| Connectivity | `Test-StorageSyncNetworkConnectivity` (agent module) |
| Performance counters | *AFS Bytes Transferred*, *AFS Sync Operations* (perfmon) |

A good baseline: metric alert on *Server online status* (`max < 1` over 1 hour), on *Files not syncing*
(`> 100`) and on *Sync session result* (`< 1`), each sent to an action group. Metrics arrive about every
15 minutes, so very short evaluation windows produce noise.

### 5. Migrating DFS Replication to Azure File Sync (5.1.e)

Azure File Sync replaces DFS-R (multi-site replication) — it does **not** replace DFS Namespaces, which
keep working with the same folder targets. DFS-R and Azure File Sync must not replicate the same data in
parallel on the long term. Supported sequence (one replicated folder):

1. Create the Azure file share and sync group (Transaction optimized tier during the migration).
2. Pick **one** DFS-R member (usually the hub with the full data set) and install/register the agent.
3. Create the first server endpoint on that member **without cloud tiering** — it uploads the data.
4. Wait for the initial upload (events 9102 with upload direction, 0 per-item errors).
5. Stop DFS-R for the other members: `Set-DfsrMembership -DisableMembership $true` per member, then `Update-DfsrConfigurationFromAD`.
6. On each other member install the agent and create a server endpoint (data already on disk merges; no full re-download).
7. Test, then remove the replication group (`Remove-DfsReplicationGroup`) — DFS-R is retired, the data stays.
8. Enable cloud tiering on endpoints that need it and adjust policies.
9. Keep DFS-N targets unchanged (users see no difference) or point them to the new servers.
10. Move the share to its long-term access tier.

Co-existence rules: never put a server endpoint on a DFS-R replicated folder that is still active; DFS-R
read-only members are not needed (use namespace-only download instead); the DFS-R staging folder is not synced.

### 6. Migrating file shares to Azure Files (5.1.f)

| Path | When | Tool |
|---|---|---|
| **Azure File Sync** | Keep a local cache or migrate with minimum downtime; ACLs, timestamps kept | Register the old server, endpoint on the data, cut over |
| **Robocopy** to the mounted share | Direct cutover to Azure Files (no cache) | `robocopy <src> <dst> /MIR /COPY:DATSO /DCOPY:DAT /B /MT:16 /R:2 /W:1 /NP /UNILOG:<log>`; repeat passes, final pass during a freeze |
| **Storage Migration Service** (Windows Admin Center) | Move an old Windows/Samba server to a new Windows Server (on-premises or Azure VM) and **cut over identity** (name, IP); optionally tier with Azure File Sync on the destination | Inventory → transfer → cut over; orchestrator on Windows Server 2019+ |
| **Azure Storage Mover / AzCopy / Data Box** | Large or offline transfers | AzCopy uses REST (does not keep NTFS ACLs over SMB semantics); Data Box for very large offline seeding |

Copy with an identity that can write ACLs at the destination: *Storage File Data SMB Admin* (or
*Elevated Contributor*) with identity-based mount, or a temporary key-based mount — never a REST-only role.

### 7. SMB over QUIC (5.2.d)

SMB over QUIC carries SMB 3.1.1 inside **QUIC** (UDP **443**, TLS 1.3), giving a "SMB VPN" for remote
clients without opening TCP 445. Availability: **Windows Server 2025 all editions** (server), Windows
Server 2022 **Datacenter: Azure Edition** only; clients Windows 11 (and Windows Server 2025 as client).

| Requirement | Detail |
|---|---|
| Certificate on the server | Server Authentication EKU, SAN with every name clients use, private key, trusted by clients (public CA or AD CS with the chain distributed) |
| Mapping | `New-SmbServerCertificateMapping -Name <fqdn> -Thumbprint <thumb> -StoreName My` (or Windows Admin Center *File and Storage settings*) |
| Firewall | Inbound **UDP 443** to the file server; TCP 445 can stay blocked from outside |
| Kerberos from the Internet | Optional **KDC proxy** (`kpssvc`) on the file server plus the client policy *Specify KDC proxy servers for Kerberos clients*; otherwise NTLMv2 is used |
| Client access control (2025) | `Set-SmbServerCertificateMapping -RequireClientAuthentication $true` then `Grant-SmbClientAccessToServer` per client certificate (SHA256 or issuer) |
| Client usage | `New-SmbMapping -RemotePath \\fs.corp.example.com\Data -TransportType QUIC` or `net use ... /TRANSPORT:QUIC` |

Signing is not needed over QUIC because TLS 1.3 already protects the session; SMB encryption on top is
allowed. Audit client access events in `Microsoft-Windows-SMBServer/Operational` and connection failures in
`Microsoft-Windows-SMBClient/Connectivity` (event 30832 = QUIC connection failure on the client).

### 8. BitLocker on Windows Server (5.3.j)

BitLocker is a **feature** on Windows Server (`Install-WindowsFeature BitLocker -IncludeManagementTools`, restart).

| Item | Detail |
|---|---|
| Algorithm | XTS-AES 128 by default (fixed/OS drives); XTS-AES 256 by policy |
| Protectors | TPM, TPM+PIN, TPM+startup key, **recovery password** (48 digits), recovery key file, password (data drives), **auto-unlock** (data drives, needs an encrypted OS drive), **Network Unlock** (DHCP + WDS + certificate) for headless servers, AD account/group (SID protector, clusters/CSV) |
| VM support | Generation 2 Hyper-V VM with **vTPM** (key protector stored in the VM), or a startup key on Gen 1 |
| Escrow | GPO *Choose how BitLocker-protected operating system/fixed drives can be recovered* + *Do not enable BitLocker until recovery information is stored in AD DS*; existing volumes: `Backup-BitLockerKeyProtector` |
| Storage in AD | Child objects `msFVE-RecoveryInformation` under the computer object (attribute `msFVE-RecoveryPassword`); readable by Domain Admins by default; the *BitLocker Recovery Password Viewer* tab is part of RSAT |
| Maintenance | `Suspend-BitLocker -RebootCount n` before firmware/boot changes, `Resume-BitLocker` after |

Used-space-only encryption is fast on new volumes; full encryption is recommended for volumes that held
data. Encrypt cluster volumes before adding them to CSV or use `Enable-BitLocker` on CSV in maintenance mode
with an AD account protector for the cluster name object (CNO).

### 9. Recovering encrypted volumes (5.3.k)

| Situation | Action |
|---|---|
| Recovery screen at boot (TPM measurements changed: firmware update, boot order, Secure Boot change, vTPM moved) | Enter the 48-digit recovery password; match the **first 8 characters of the Key ID** shown on screen with the AD/Entra record; then `manage-bde -protectors -add C: -tpm` if needed and **rotate** the password |
| Data volume locked (auto-unlock removed, moved to another server) | `Unlock-BitLocker -MountPoint E: -RecoveryPassword <48 digits>` or `manage-bde -unlock E: -rp ...` |
| Password used and therefore disclosed | Rotate: remove the old recovery password protector, add a new one, back it up to AD DS |
| Damaged volume metadata | `repair-bde <src> <dst> -rp <password>` or `-kp <key package>`; the destination (same size or larger) is overwritten |
| Key package for disaster recovery | Store a key package with the recovery password (AD escrow GPO option *Backup recovery passwords and key packages*) |

### 10. Encryption on Azure VMs (7.2.g)

| Option | What it does | Notes |
|---|---|---|
| Server-side encryption (SSE) with platform-managed keys | Always on for managed disks | No action |
| SSE with customer-managed keys | Disk encryption set + Key Vault key | You manage key rotation and access |
| **Encryption at host** | Encrypts temp disk and caches on the host, end to end | Recommended; feature `EncryptionAtHost` must be registered on the subscription; VM size must support it; VM deallocated to enable |
| **Azure Disk Encryption (ADE)** | BitLocker inside the guest, keys in Key Vault | Announced for retirement (**15 September 2028**); Key Vault must have *enabled for disk encryption*; migrate to encryption at host |

Typical ADE failures: Key Vault not enabled for disk encryption, Key Vault in another region, extension
`AzureDiskEncryption` provisioning failed, unsupported VM size/memory, Group Policy in the guest blocking
BitLocker without TPM (Azure VMs use a key file + BEK volume, not TPM).

## Configuration Reference

```powershell
# --- Azure Files (Az PowerShell, after Connect-AzAccount) ---
$rg = 'rg-lab-files'; $loc = 'westeurope'; $sa = 'stlabfiles<unique>'
New-AzResourceGroup -Name $rg -Location $loc -Tag @{ lab = 'win-lab-06-05' }
New-AzStorageAccount -ResourceGroupName $rg -Name $sa -Location $loc -Kind StorageV2 -SkuName Standard_LRS `
    -EnableHttpsTrafficOnly $true -MinimumTlsVersion TLS1_2 -AllowBlobPublicAccess $false
New-AzRmStorageShare -ResourceGroupName $rg -StorageAccountName $sa -Name finance -QuotaGiB 100 -AccessTier TransactionOptimized
Update-AzStorageFileServiceProperty -ResourceGroupName $rg -StorageAccountName $sa -EnableShareDeleteRetentionPolicy $true -ShareRetentionDays 7

# --- Identity-based access with AD DS (AzFilesHybrid module, run on a domain-joined host) ---
Join-AzStorageAccount -ResourceGroupName $rg -StorageAccountName $sa -DomainAccountType ComputerAccount `
    -OrganizationalUnitDistinguishedName 'OU=AzureFiles,OU=Servers,DC=corp,DC=example,DC=com'
New-AzRoleAssignment -SignInName alice@corp.example.com -RoleDefinitionName 'Storage File Data SMB Share Contributor' `
    -Scope "$((Get-AzStorageAccount -ResourceGroupName $rg -Name $sa).Id)/fileServices/default/fileshares/finance"

# --- Azure File Sync ---
$sss = New-AzStorageSyncService -ResourceGroupName $rg -Name sss-lab -Location $loc
$sg  = New-AzStorageSyncGroup -ParentObject $sss -Name finance
New-AzStorageSyncCloudEndpoint -ParentObject $sg -Name finance-cloud `
    -StorageAccountResourceId (Get-AzStorageAccount -ResourceGroupName $rg -Name $sa).Id -AzureFileShareName finance
Register-AzStorageSyncServer -ParentObject $sss                              # on the file server
New-AzStorageSyncServerEndpoint -ParentObject $sg -Name SRV-FS01-finance -ServerResourceId $server.ResourceId `
    -ServerLocalPath 'D:\Finance' -CloudTiering -VolumeFreeSpacePercent 20 -TierFilesOlderThanDays 30

# --- SMB over QUIC (file server) ---
$cert = Get-ChildItem Cert:\LocalMachine\My | Where-Object { $_.DnsNameList.Unicode -contains 'fs.corp.example.com' }
New-SmbServerCertificateMapping -Name fs.corp.example.com -Thumbprint $cert.Thumbprint -StoreName My
New-NetFirewallRule -DisplayName 'SMB over QUIC (UDP 443)' -Direction Inbound -Protocol UDP -LocalPort 443 -Action Allow

# --- BitLocker on a data volume with AD escrow ---
Install-WindowsFeature BitLocker -IncludeManagementTools -Restart
Enable-BitLocker -MountPoint E: -EncryptionMethod XtsAes256 -RecoveryPasswordProtector -UsedSpaceOnly
$kp = (Get-BitLockerVolume E:).KeyProtector | Where-Object KeyProtectorType -eq RecoveryPassword
Backup-BitLockerKeyProtector -MountPoint E: -KeyProtectorId $kp.KeyProtectorId
```

## Verification Commands

| Command | Proves |
|---|---|
| `Get-AzRmStorageShare -ResourceGroupName $rg -StorageAccountName $sa \| Select Name, QuotaGiB, AccessTier` | Shares, quota and tier |
| `Test-NetConnection <account>.file.core.windows.net -Port 445` | TCP 445 path and name resolution (private endpoint returns a 10.x address) |
| `(Get-AzStorageAccount -ResourceGroupName $rg -Name $sa).AzureFilesIdentityBasedAuth` | Identity source (`AD`, `AADKERB`, `AADDS`) |
| `Get-AzRoleAssignment -Scope <share scope>` | Share-level roles |
| `Get-StorageSyncServerEndpoint` / portal *Sync group* blade | Endpoint health and tiering status |
| `Get-WinEvent -LogName Microsoft-FileSync-Agent/Telemetry -MaxEvents 20 \| Where Id -eq 9102` | Last sync sessions and per-item error counts |
| `Debug-StorageSyncServer -FileSyncErrorsReport` | Files that do not sync and why |
| `Get-SmbServerCertificateMapping`; client `Get-SmbConnection \| Select ServerName, Dialect` | QUIC mapping; client `Get-SmbMultichannelConnection` is not used by QUIC — check `Get-SmbMapping` *TransportType* |
| `Get-BitLockerVolume \| Select MountPoint, VolumeStatus, ProtectionStatus, KeyProtector` | Encryption state and protectors |
| `Get-ADObject -SearchBase (Get-ADComputer SRV01).DistinguishedName -Filter 'objectClass -eq "msFVE-RecoveryInformation"' -Properties msFVE-RecoveryPassword` | Recovery password escrowed in AD DS |
| `Get-AzVM -Name <vm> \| Select -Expand SecurityProfile` | `EncryptionAtHost` true on an Azure VM |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| `New-PSDrive` / `net use` error 53 or 67 to `*.file.core.windows.net` | TCP 445 blocked, or the client does not support SMB 3.x encryption while *secure transfer required* is on | `Test-NetConnection -Port 445`; use VPN/private endpoint or Azure File Sync |
| Error 5 *Access denied* with identity-based auth | No share-level role/default permission, Windows ACL denies, storage firewall rejects the source network | `Get-AzRoleAssignment`; `icacls`; storage *Networking* blade |
| Kerberos fails to the storage account (NTLM fallback) | Account not joined (`Join-AzStorageAccount`), missing SPN `cifs/<account>.file.core.windows.net`, AES not set on the AD object | `Debug-AzStorageAccountAuth`; `klist get cifs/<account>.file.core.windows.net` |
| Registered server *Appears offline* | Agent service stopped, proxy/firewall blocks 443, agent expired | `Test-StorageSyncNetworkConnectivity`; `Get-Service FileSyncSvc`; update agent |
| *Files not syncing* rises | Invalid characters, path too long, file locked, ACL too large | `Debug-StorageSyncServer -FileSyncErrorsReport`; events 9121 |
| Volume full despite cloud tiering | Backup/antivirus recalls tiered files; tiering disabled; system volume | Tiering-aware backup; check recall events and policies |
| SMB over QUIC client falls back to TCP or fails (30832) | UDP 443 blocked, certificate name/SAN mismatch, chain not trusted, mapping missing | `Get-SmbServerCertificateMapping`; client trusts root; firewall UDP 443 |
| BitLocker recovery screen after maintenance | TPM measurements changed without `Suspend-BitLocker` | Recovery password, then rotate; suspend before next change |
| No recovery password in AD DS | GPO not applied when the volume was encrypted, DC unreachable | `Backup-BitLockerKeyProtector`; check GPO with `gpresult` |
| `Set-AzVMDiskEncryptionExtension` fails | Key Vault not enabled for disk encryption, wrong region | `Update-AzKeyVault -EnabledForDiskEncryption $true`; same region |

## Knowledge Check

**Q1.** A branch office ISP blocks TCP 445. Which two designs give the branch access to the data in an Azure file share?

<details><summary>Answer</summary>

Azure File Sync with a local server endpoint (sync over HTTPS 443, users use the local server), or a site-to-site VPN/ExpressRoute with a private endpoint for the storage account. SMB over QUIC is a Windows Server file server feature and does not apply to the Azure Files endpoint itself.

</details>

**Q2.** Users authenticate successfully with Kerberos to an Azure file share but get *Access denied*. Windows ACLs allow them. What is missing?

<details><summary>Answer</summary>

A share-level permission: an Azure RBAC role such as *Storage File Data SMB Share Contributor* on the share (or the default share-level permission). Both layers must allow access.

</details>

**Q3.** Can one Windows Server be registered with two Storage Sync Services to sync two departments to different subscriptions?

<details><summary>Answer</summary>

No. A server registers with exactly one Storage Sync Service. Use one service with two sync groups, or two servers.

</details>

**Q4.** A volume of 1 TiB hosts two server endpoints with volume free space policies of 10% and 30%. What applies?

<details><summary>Answer</summary>

The highest value, 30%, applies to the whole volume; about 300 GiB is kept free and the coolest files on either endpoint are tiered.

</details>

**Q5.** During a DFS-R migration, when do you remove the DFS Replication group?

<details><summary>Answer</summary>

After the first server endpoint has uploaded the data, DFS-R membership was disabled on the other members and their server endpoints were created and tested — before you turn on cloud tiering. DFS Namespaces stay.

</details>

**Q6.** Which metric and condition detect a registered server that stopped talking to Azure?

<details><summary>Answer</summary>

*Server online status* (heartbeat) with aggregation **Maximum** `< 1` over a window such as one hour, split by server name.

</details>

**Q7.** Which Windows Server editions can host SMB over QUIC in a 2025 estate, and which port must reach the server?

<details><summary>Answer</summary>

All Windows Server 2025 editions (2022 needs Datacenter: Azure Edition). Inbound UDP 443.

</details>

**Q8.** A server shows the BitLocker recovery screen after a BIOS update. After unlocking, what two actions follow?

<details><summary>Answer</summary>

Rotate the disclosed recovery password (remove and add a recovery password protector, back it up to AD DS) and use `Suspend-BitLocker` before future firmware changes.

</details>

**Q9.** Which tool rebuilds data from a BitLocker volume whose metadata is damaged, and what does it need?

<details><summary>Answer</summary>

`repair-bde` with the recovery password (`-rp`) or a key package (`-kp`) and an output volume at least as large as the source (it is overwritten).

</details>

**Q10.** Why should new Azure VM designs prefer encryption at host over Azure Disk Encryption?

<details><summary>Answer</summary>

Encryption at host encrypts caches and temp disks end to end without guest agents or Key Vault dependencies, and ADE is scheduled for retirement on 15 September 2028.

</details>

## Labs

| Lab | Level | Purpose | Time |
|---|---|---|---|
| [win-lab-06-05-01-azure-file-share-basics](labs/win-lab-06-05-01-azure-file-share-basics/README.md) | Fundamentals | Storage account, share, quota, tiers, snapshots, soft delete, key-based mount and a first Robocopy migration | 90 min |
| [win-lab-06-05-02-azure-file-sync-deployment](labs/win-lab-06-05-02-azure-file-sync-deployment/README.md) | Fundamentals | Storage Sync Service, register a server, sync group, cloud tiering, recall, monitoring basics, DFS-R replacement plan | 120 min |
| [win-lab-06-05-03-identity-based-azure-files-migration](labs/win-lab-06-05-03-identity-based-azure-files-migration/README.md) | Intermediate | AD DS authentication for Azure Files, share RBAC + Windows ACLs, ACL-preserving migration with Robocopy and an access-denied ticket | 150 min |
| [win-lab-06-05-04-dfsr-to-file-sync-migration](labs/win-lab-06-05-04-dfsr-to-file-sync-migration/README.md) | Intermediate | Migrate a two-member DFS-R folder behind a DFS namespace to Azure File Sync, add alerts and fix a sync-error ticket | 180 min |
| [win-lab-06-05-05-hybrid-file-services-fault-hunt](labs/win-lab-06-05-05-hybrid-file-services-fault-hunt/README.md) | Advanced | Six-fault hunt across private endpoint DNS, RBAC, ACLs, sync health, tiering, change detection and migration cutover | 210 min |
| [win-lab-06-05-06-smb-over-quic-deployment](labs/win-lab-06-05-06-smb-over-quic-deployment/README.md) | Fundamentals | AD CS certificate, SMB over QUIC mapping, UDP 443, Windows 11 client over QUIC only, KDC proxy | 120 min |
| [win-lab-06-05-07-smb-over-quic-fault-hunt](labs/win-lab-06-05-07-smb-over-quic-fault-hunt/README.md) | Advanced | Client access control with certificates, then five injected QUIC/SMB security faults with an answer key | 180 min |
| [win-lab-06-05-08-bitlocker-server-volumes](labs/win-lab-06-05-08-bitlocker-server-volumes/README.md) | Fundamentals | BitLocker on a vTPM VM: OS and data volumes, auto-unlock, AD DS escrow, unlock with the recovery password and rotate | 90 min |
| [win-lab-06-05-09-azure-vm-disk-encryption](labs/win-lab-06-05-09-azure-vm-disk-encryption/README.md) | Intermediate | Encryption at host vs Azure Disk Encryption on a Windows Server Azure VM, with two encryption tickets | 120 min |
| [win-lab-06-05-10-encrypted-volume-recovery-hunt](labs/win-lab-06-05-10-encrypted-volume-recovery-hunt/README.md) | Advanced | Recovery-mode boot, missing escrow, locked data volume, damaged metadata with `repair-bde`, key rotation audit | 180 min |

### References

- Azure Files planning: <https://learn.microsoft.com/azure/storage/files/storage-files-planning>
- Identity-based access with AD DS: <https://learn.microsoft.com/azure/storage/files/storage-files-identity-ad-ds-overview>
- Share-level permissions: <https://learn.microsoft.com/azure/storage/files/storage-files-identity-assign-share-level-permissions>
- Azure File Sync planning and deployment: <https://learn.microsoft.com/azure/storage/file-sync/file-sync-planning>
- Monitor Azure File Sync: <https://learn.microsoft.com/azure/storage/file-sync/file-sync-monitoring>
- Migrate DFS-R to Azure File Sync: <https://learn.microsoft.com/azure/storage/files/storage-files-migration-overview>
- Storage Migration Service: <https://learn.microsoft.com/windows-server/storage/storage-migration-service/overview>
- SMB over QUIC: <https://learn.microsoft.com/windows-server/storage/file-server/smb-over-quic>
- BitLocker overview: <https://learn.microsoft.com/windows/security/operating-system-security/data-protection/bitlocker/>
- Azure disk encryption overview: <https://learn.microsoft.com/azure/virtual-machines/disk-encryption-overview>

## ملخص بالعربية

**Azure Files** خدمة مشاركات ملفات مُدارة عبر SMB 3.x على المنفذ TCP 445، وتُنشأ داخل حساب تخزين
(StorageV2 على HDD أو FileStorage على SSD) نختار له التكرار (LRS/ZRS/GRS) ونموذج الفوترة ومستوى الوصول،
ونحميها بلقطات المشاركة والحذف المؤقت وAzure Backup. الصلاحيات طبقتان: دور RBAC على مستوى المشاركة
(مثل Storage File Data SMB Share Contributor) ثم صلاحيات Windows ACL على المجلدات، مع مصدر هوية واحد
(AD DS أو Entra Kerberos أو Entra Domain Services)، ومفتاح الحساب صلاحية مطلقة تُحفظ للطوارئ فقط.

**Azure File Sync** يجعل المشاركة السحابية هي المرجع والخوادم المحلية ذاكرات مؤقتة عبر HTTPS 443 فقط،
بمكونات: خدمة مزامنة واحدة لكل خادم، ومجموعة مزامنة بنقطة سحابية واحدة ونقاط خوادم على وحدات NTFS،
والطبقات السحابية (سياسة المساحة الحرة لها الأولوية على سياسة التاريخ). نراقبه بمقاييس Azure Monitor
والأحداث 9102 و9121 وتقرير أخطاء الملفات، ونرحّل DFS-R إليه بخطوات مرتبة مع إبقاء DFS Namespaces.

**SMB over QUIC** في Windows Server 2025 ينقل SMB داخل QUIC على UDP 443 مع TLS 1.3 وشهادة صحيحة،
ويمكن تقييد العملاء بالشهادات واستخدام KDC Proxy. أما **BitLocker** فيحمي وحدات الخادم (vTPM في الأجهزة
الافتراضية من الجيل الثاني)، ويجب حفظ كلمة الاسترداد في AD DS وتدويرها بعد استعمالها، ويُستخدم
`repair-bde` للوحدات التالفة. وفي Azure تُفضَّل **Encryption at host** لأن Azure Disk Encryption سيتوقف في 2028.
