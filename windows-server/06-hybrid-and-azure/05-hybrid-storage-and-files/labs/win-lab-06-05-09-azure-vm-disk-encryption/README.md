# Lab 06-05-09 — Azure VM Disk Encryption: Encryption at Host versus Azure Disk Encryption, with Key Vault and Migration Tickets

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-05-09-azure-vm-disk-encryption` |
| Track / Module | Windows Server — [06-05 Hybrid Storage and Files](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — build, ticket, migrate, ticket |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | Any local VM or PC as admin workstation + your own Azure subscription |
| Requirements | Azure subscription; Az PowerShell (Compute, KeyVault) — section 3 |
| Exam mapping | AZ-802 7.2.g, 5.3.k (confirm on learn.microsoft.com) |
| Scope | Modern — Azure IaaS Windows Server 2025 |
| Validation status | Static review — not executed against a live subscription; outputs are representative |

> **Cost.** One Standard_D2s_v5 VM (about the price of a coffee per working day; **deallocate** it when you pause),
> its disks, a Key Vault. Tag `lab=win-lab-06-05-09`; cleanup deletes the resource group and purges the vault.

## 1. Objective

- Compare the Azure disk encryption options (SSE with platform keys, SSE with customer-managed keys, encryption at host, Azure Disk Encryption) and pick one for a given requirement.
- Encrypt a Windows VM with **Azure Disk Encryption (ADE)**, diagnose a Key Vault configuration failure and verify BitLocker inside the guest.
- Migrate the VM to **encryption at host**: feature registration, size capability, deallocation, and the rule that ADE and encryption at host do not mix.
- Use one read-only report (`Get-LabVmEncryptionReport.ps1`) as the evidence source for every ticket.

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | ADE completes: OS volume `Encrypted` | `Get-AzVMDiskEncryptionStatus` |
| S2 | Inside the guest `manage-bde -status C:` shows Protection On with an external key protector | Run Command output |
| S3 | After migration: `VmEncryptionAtHost True`, ADE extension `not installed`, OS volume not BitLocker-encrypted | Report |
| S4 | Two tickets documented with evidence and fix | Notes |

## 2. Scenario

An application VM in Azure must "encrypt everything including temp disk and caches". A former admin started with ADE
(BitLocker in the guest with keys in Key Vault). Since ADE is scheduled for retirement on 15 September 2028, the
architect wants the VM on encryption at host. You reproduce the old setup, fix its deployment error, then migrate.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| ADMIN01 | Admin workstation (or Azure Cloud Shell) | Windows 11 / Windows Server 2025 with Az PowerShell | 1 |
| vm-enc01 | Windows Server 2025 Datacenter Azure VM, no public IP | Standard_D2s_v5 | 1 |
| kv-lab-enc&lt;suffix&gt; | Key Vault, same region | Standard | 1 |

**Requirements (lab.yaml `requirements`):**

- Azure subscription you own; cost drivers listed above.
- Az PowerShell 12.x+ (`Az.Compute`, `Az.KeyVault`) or Cloud Shell.
- Any local VM/PC as admin workstation (Hyper-V, VirtualBox or VMware Workstation).

## 4. Topology

```mermaid
flowchart LR
    ADM["ADMIN01 10.0.100.50<br/>Az PowerShell"] -- "HTTPS 443 ARM" --> RG
    subgraph RG["rg-lab-06-05-09 (westeurope)"]
      VM["vm-enc01 10.5.100.20<br/>snet-servers · no public IP"]
      KV["kv-lab-enc&lt;suffix&gt;<br/>EnabledForDiskEncryption"]
      D["OS + data managed disks<br/>SSE platform keys (always)"]
      VM --- D
      VM -. "ADE: BEK secret" .-> KV
    end
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Notes |
|---|---|---|---|
| ADMIN01 | Ethernet | 10.0.100.50/24 | NAT to the Internet |
| vm-enc01 | NIC | 10.5.100.20/24 (vnet-lab 10.5.0.0/16) | Managed with Run Command, no inbound ports |

## 6. VLAN Table

| Network | Subnet | Use |
|---|---|---|
| vnet-lab / snet-servers | 10.5.100.0/24 | vm-enc01 |

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Get-LabVmEncryptionReport.ps1](scripts/Get-LabVmEncryptionReport.ps1) | ADMIN01 | Read-only report: feature registration, size capability, power state, EAH flag, ADE extension/status, disk encryption type, Key Vault flag |

## 8. Implementation Steps

### Task 1 — Decide (answers in section 12)

| Requirement | Which option satisfies it? |
|---|---|
| Encrypt temp disk and host caches, no guest agent, no Key Vault dependency | |
| Customer controls the key and its rotation | |
| Encryption visible inside Windows as BitLocker | |
| Nothing to configure, data at rest encrypted | |

### Task 2 — Deploy the VM and the vault

```powershell
Connect-AzAccount
$rg='rg-lab-06-05-09'; $loc='westeurope'; $kvName='kv-lab-enc4821'
New-AzResourceGroup $rg -Location $loc -Tag @{lab='win-lab-06-05-09'}
$cred = Get-Credential -Message 'Local admin for vm-enc01'
New-AzVM -ResourceGroupName $rg -Name vm-enc01 -Location $loc -Image 'MicrosoftWindowsServer:WindowsServer:2025-datacenter-azure-edition:latest' `
  -Size Standard_D2s_v5 -Credential $cred -VirtualNetworkName vnet-lab -AddressPrefix 10.5.0.0/16 -SubnetName snet-servers `
  -SubnetAddressPrefix 10.5.100.0/24 -PublicIpAddressName '' -OpenPorts @()
New-AzKeyVault -ResourceGroupName $rg -VaultName $kvName -Location $loc -Tag @{lab='win-lab-06-05-09'}   # deliberately without disk-encryption access
```

If your Az version rejects an empty public IP name, create the NIC first and attach it; the VM needs no public IP.

### Task 3 — Ticket 1: ADE fails

```powershell
$kv = Get-AzKeyVault -VaultName $kvName
Set-AzVMDiskEncryptionExtension -ResourceGroupName $rg -VMName vm-enc01 -DiskEncryptionKeyVaultUrl $kv.VaultUri `
  -DiskEncryptionKeyVaultId $kv.ResourceId -VolumeType All
```

The command fails. Diagnose with `.\Get-LabVmEncryptionReport.ps1 -KeyVaultName $kvName` and the error text, fix the
vault, rerun, then prove S1 and S2:

```powershell
Get-AzVMDiskEncryptionStatus -ResourceGroupName $rg -VMName vm-enc01
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-enc01 -CommandId RunPowerShellScript -ScriptString 'manage-bde -status C:'
Get-AzKeyVaultSecret -VaultName $kvName | Select-Object Name, Tags     # the BitLocker encryption key (BEK) secret per volume
```

### Task 4 — Migrate to encryption at host

```powershell
Register-AzProviderFeature -FeatureName EncryptionAtHost -ProviderNamespace Microsoft.Compute
Get-AzProviderFeature -FeatureName EncryptionAtHost -ProviderNamespace Microsoft.Compute   # wait for Registered
Stop-AzVM -ResourceGroupName $rg -Name vm-enc01 -Force
$vm = Get-AzVM -ResourceGroupName $rg -Name vm-enc01
Update-AzVM -ResourceGroupName $rg -VM $vm -EncryptionAtHost $true
```

### Task 5 — Ticket 2: migration blocked

The update fails. Use the report: which preconditions are met (feature registered, size capable, VM deallocated) and
which is not? Fix it so that S3 is met. Hint: read the *Encryption on Azure VMs* table in the module README and the
current Microsoft Learn guidance for disabling ADE on Windows before you change anything.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Vault flag (after ticket 1) | `(Get-AzKeyVault -VaultName $kvName).EnabledForDiskEncryption` | True |
| ADE status | `Get-AzVMDiskEncryptionStatus` | OS `Encrypted` (before migration) |
| Guest | Run Command `manage-bde -status C:` | Protection On, *External Key* protector (no TPM) |
| Feature | `Get-AzProviderFeature -FeatureName EncryptionAtHost ...` | Registered |
| Final state | `Get-LabVmEncryptionReport.ps1` | `VmEncryptionAtHost True`, ADE `not installed`, disks `EncryptionAtRestWithPlatformKey` |

## 10. Expected Output

```text
PS> .\Get-LabVmEncryptionReport.ps1 -KeyVaultName kv-lab-enc4821      # during ticket 1
VM                        : vm-enc01 (Standard_D2s_v5, westeurope)
PowerState                : VM running
FeatureEncryptionAtHost   : NotRegistered
SizeSupportsEncryptAtHost : True
VmEncryptionAtHost        : False
AdeExtension              : AzureDiskEncryption Failed
AdeOsVolume               : NotEncrypted
AdeDataVolumes            : NotEncrypted
Disk vm-enc01_OsDisk_1    : EncryptionAtRestWithPlatformKey; ADE settings: False
KeyVault                  : kv-lab-enc4821 in westeurope; EnabledForDiskEncryption=False
```

## 11. Troubleshooting Scenarios

<details><summary>Ticket 1 — ADE deployment fails</summary>

**Evidence:** `EnabledForDiskEncryption=False`; the cmdlet/extension error says the vault is not enabled for disk encryption.
**Root cause:** ADE needs the vault access policy flag *Azure Disk Encryption for volume encryption* (and the vault in the same region and subscription as the VM).
**Fix:** `Set-AzKeyVaultAccessPolicy -VaultName $kvName -EnabledForDiskEncryption`, rerun `Set-AzVMDiskEncryptionExtension`. Other ADE failures to recognise: vault in another region, VM size below the documented memory minimum, a guest GPO that requires a TPM for BitLocker (Azure ADE uses an external key on the BEK volume).

</details>

<details><summary>Ticket 2 — encryption at host refused</summary>

**Evidence:** feature *Registered*, size capable, VM deallocated — but the ADE extension and disk `EncryptionSettingsCollection` are still present.
**Root cause:** a VM cannot use encryption at host while Azure Disk Encryption is (or was left) enabled on its disks.
**Fix (Windows):** start the VM, `Disable-AzVMDiskEncryption -ResourceGroupName $rg -VMName vm-enc01 -VolumeType All`, wait until `Get-AzVMDiskEncryptionStatus` shows `NotEncrypted`, `Remove-AzVMDiskEncryptionExtension`, deallocate, `Update-AzVM -EncryptionAtHost $true`, start. Microsoft's guidance may require a new VM in some cases — follow the current Learn article. Other causes of the same error: feature still *Registering* (re-register the `Microsoft.Compute` provider after it completes), size without `EncryptionAtHostSupported`, VM not deallocated.

</details>

## 12. Final Solution

Task 1 answers: **encryption at host**; **SSE with customer-managed keys** (disk encryption set + Key Vault key, can be
combined with encryption at host); **ADE**; **SSE with platform-managed keys** (always on). Final state: vm-enc01 runs
with `EncryptionAtHost = True`, no ADE extension, platform-key SSE on its disks, BitLocker not used inside the guest;
the Key Vault and the VM are ready to be deleted.

## 13. Lessons Learned

- Managed disks are always encrypted at rest; the question is *what else* (temp disk, caches, your own keys).
- ADE is guest BitLocker with Key Vault plumbing: vault flag, region and guest policy break it; it is on a retirement path.
- Encryption at host has three preconditions (feature, size, deallocated) and is exclusive with ADE.
- A single read-only report beats guessing across portal blades.

## 14. Cleanup and Reset

```powershell
Remove-AzResourceGroup -Name rg-lab-06-05-09 -Force
Remove-AzKeyVault -VaultName kv-lab-enc4821 -Location westeurope -InRemovedState -Force   # purge the soft-deleted vault
# optional: Unregister-AzProviderFeature -FeatureName EncryptionAtHost -ProviderNamespace Microsoft.Compute
```

Keep the feature registration if later labs use encryption at host; it has no cost.
