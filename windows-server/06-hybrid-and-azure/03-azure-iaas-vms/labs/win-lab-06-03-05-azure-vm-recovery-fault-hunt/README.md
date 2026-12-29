# Lab 06-03-05 — Azure Windows Server VM Fault Hunt: Serial Console, Run Command, Network Watcher and Seven Injected Faults

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-03-05-azure-vm-recovery-fault-hunt` |
| Track / Module | Windows Server — [06-03 Windows Server VMs in Azure](../../README.md) |
| Level | Advanced (lab.yaml `level: advanced`) — multi-fault troubleshooting across storage, capacity, placement, access and networking |
| Difficulty | Expert |
| Estimated time | 240 minutes |
| Platforms | Microsoft Azure; PowerShell 7 workstation and browser |
| Requirements | Azure subscription; VM Contributor for serial console; Network Watcher; two `Standard_B2s_v2` VMs, a Standard public IP, Bastion Basic while deployed; optional Defender for Servers P2; cloud lab (emulator topology is a diagram aid only) |
| Exam mapping | AZ-802 3.2.a–3.2.e — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2025 on Azure IaaS |
| Validation status | Static review — not deployed by the authors; outputs are representative |

## 1. Objective

- Recover a VM that lost network connectivity because of in-guest IP settings, **without RDP**, using boot diagnostics and the **serial console (SAC)**.
- Recognise a broken **VM agent** (Run Command and extensions failing) and repair the blocked path to 168.63.129.16.
- Bring an **offline data disk** back and fix the SAN policy that caused it.
- Handle a **resize request** that Azure cannot execute directly, and plan the supported alternative.
- Find an Internet-exposed RDP rule with **effective security rules** and **IP flow verify**, and remove the exposure.
- Fix an **undersized Bastion subnet** and deploy Bastion.
- Attach storage across **zones** correctly by moving a disk through a snapshot.

## 2. Scenario

You inherit the Azure estate of a small Corp Example branch. A weekend "hardening" change, a vendor visit and a few
half-finished tickets left the file server `vm-fs01` unreachable, its share drive missing, the management VM
`vm-mgmt01` refusing Run Command, RDP open to the Internet and a Bastion deployment that keeps failing. Monday's
ticket queue also asks for a bigger VM with a temp disk and for a 16 GiB disk to be added to the file server. Restore
service, close the exposure, and write down the root cause of each problem.

## 3. Required Devices

| Item | Role | Product / SKU | Free option | Qty |
|---|---|---|---|---|
| vm-fs01 | File server | `Standard_B2s_v2` (no temp disk), zone 1, Standard public IP, NIC NSG, 32 GiB data disk | — | 1 |
| vm-mgmt01 | Management / test client | `Standard_B2s_v2`, no public IP | — | 1 |
| Azure Bastion | Created during the lab | Basic SKU, `AzureBastionSubnet` /26, Standard public IP | Developer SKU where offered (does not need the subnet) | 1 |
| Network Watcher | Diagnostics | Regional, created automatically | Free tier for the checks used | 1 |
| ADMIN | Workstation | PowerShell 7 + Az + Bicep; browser | Free | 1 |

**Cost drivers:** two VMs while running, the public IP, Bastion Basic per hour once deployed, extra disks/snapshots.

## 4. Topology

```mermaid
flowchart LR
    INET["Internet"] -- "pip-vm-fs01 (Standard, zone 1)" --> FS
    subgraph RG["rg-lab-0603-05 — vnet-lab 10.20.0.0/16"]
        subgraph SN["snet-servers 10.20.1.0/24"]
            FS["vm-fs01 (zone 1)<br/>NIC 10.20.1.30 + nsg-vm-fs01<br/>LUN0 F: Shares"]
            MG["vm-mgmt01<br/>10.20.1.40"]
        end
        BSN["AzureBastionSubnet<br/>(fault 6: /27 → fix /26 10.20.250.0/26)"]
        D1["datadisk-vm-fs01-01<br/>16 GiB (fault 7: wrong zone)"]
    end
    MG -- "SMB 445" --> FS
    BSN -. "RDP 3389" .-> FS
    BSN -.-> MG
```

## 5. IP Addressing Table

| Resource | Interface | Intended IPv4 | Notes |
|---|---|---|---|
| vm-fs01 | nic-vm-fs01 | 10.20.1.30 (Static on NIC) | Windows must stay on DHCP; DNS 168.63.129.16 |
| vm-mgmt01 | nic-vm-mgmt01 | 10.20.1.40 (Static on NIC) | — |
| AzureBastionSubnet | — | 10.20.250.0/26 | Created by you (fault 6) |
| Azure platform | wire server | 168.63.129.16 | DHCP, DNS, health, VM agent — never block |

## 6. VLAN Table

Not applicable — Azure VNets have no VLANs.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/main.bicep](scripts/main.bicep) | ARM | Healthy baseline (both VMs, NSG, public IP, data disk, boot diagnostics) |
| [scripts/Invoke-LabFaults.ps1](scripts/Invoke-LabFaults.ps1) | ADMIN | Injects faults 1–7 (do not read it before you finish) |

## 8. Implementation Steps

**Task 1 — Build and check the baseline.**

```powershell
Connect-AzAccount; Set-AzContext -Subscription '<lab subscription>'
$rg = 'rg-lab-0603-05'; $loc = 'westeurope'
New-AzResourceGroup -Name $rg -Location $loc -Tag @{ lab = 'win-lab-06-03-05'; purpose = 'az-802-training' } | Out-Null
$pw = Read-Host -AsSecureString -Prompt 'labadmin password (you will need it in the serial console)'
New-AzResourceGroupDeployment -ResourceGroupName $rg -TemplateFile .\scripts\main.bicep -adminPassword $pw
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-mgmt01 -CommandId RunPowerShellScript -ScriptString 'Test-NetConnection 10.20.1.30 -Port 445 | Select TcpTestSucceeded'
```

**Task 2 — Inject.** `.\scripts\Invoke-LabFaults.ps1 -Fault All`, wait five minutes.

**Task 3 — Work the queue.** Use only these tools: Azure PowerShell/CLI, portal blades (*Boot diagnostics*, *Serial
console*, *Run command*, *Network Watcher*), Bastion once fixed. For each item record **symptom → evidence → root cause
→ fix → proof**.

| # | Ticket text |
|---|---|
| 1 | "Users can't reach `\\vm-fs01` since the weekend change." |
| 2 | "Run Command and the monitoring extension time out on vm-mgmt01." |
| 3 | "After the reboot the F: drive with the shares is gone." |
| 4 | "Finance wants vm-fs01 resized to `Standard_D2ds_v5` for its fast temp disk." |
| 5 | "A vendor needed RDP last month — please check nothing was left open." |
| 6 | "Bastion deployment fails, nobody knows why." |
| 7 | "Attach the new 16 GiB disk `datadisk-vm-fs01-01` to vm-fs01." |

Useful starting commands:

```powershell
Get-AzVM -ResourceGroupName $rg -Status | Format-Table Name, PowerState, @{ n = 'Agent'; e = { (Get-AzVM -ResourceGroupName $rg -Name $_.Name -Status).VMAgent.Statuses[0].DisplayStatus } }
Get-AzVMBootDiagnosticsData -ResourceGroupName $rg -Name vm-fs01 -Windows -LocalPath $env:TEMP
$nw = Get-AzNetworkWatcher -Location $loc
Get-AzEffectiveNetworkSecurityGroup -NetworkInterfaceName nic-vm-fs01 -ResourceGroupName $rg
Test-AzNetworkWatcherIPFlow -NetworkWatcher $nw -TargetVirtualMachineId (Get-AzVM -ResourceGroupName $rg -Name vm-fs01).Id `
    -Direction Inbound -Protocol TCP -LocalIPAddress 10.20.1.30 -LocalPort 3389 -RemoteIPAddress 203.0.113.77 -RemotePort 50000
```

Serial console quick reference (portal → VM → *Serial console*): at `SAC>` type `cmd`, then `ch -si 1`, press Enter,
sign in as `labadmin` with an empty domain, and you have a command prompt; `powershell` works inside it.

## 9. Verification

**Success criteria** (state after the fixes):

| # | Criterion | Measure |
|---|---|---|
| 1 | vm-mgmt01 → vm-fs01 TCP 445 succeeds; vm-fs01 guest shows 10.20.1.30 with `Dhcp Enabled` | Run Command `Test-NetConnection`; `Get-NetIPInterface` |
| 2 | Run Command on vm-mgmt01 returns within 2 minutes; VM agent status `Ready` | `Get-AzVM -Status` |
| 3 | F: present with `F:\Shares\Finance`; SAN policy `OfflineShared` (default) or `OnlineAll` | `Get-Volume F`, `Get-StorageSetting` |
| 4 | Written answer for the resize ticket with the supported procedure; vm-fs01 unchanged or rebuilt correctly | Ticket note |
| 5 | IP flow verify from 203.0.113.77 to 10.20.1.30:3389 returns **Deny**; no rule allows 3389 from `Internet` | `Test-AzNetworkWatcherIPFlow` |
| 6 | Bastion deployed in a /26 `AzureBastionSubnet`; RDP to both VMs via Bastion works | Session test |
| 7 | A 16 GiB disk in vm-fs01's zone is attached on LUN 1 and initialized | `Get-AzDisk … Zones`, guest `Get-Volume` |

## 10. Expected Output

Representative output during the incident and after repair.

```text
Name      PowerState     Agent
----      ----------     -----
vm-fs01   VM running     Ready
vm-mgmt01 VM running     Not Ready
```

```text
SAC>cmd
The Command Prompt session was successfully launched.
EVENT:   A new channel has been created.  Use "ch -?" for channel help.
Channel: Cmd0001
SAC>ch -si 1
Please enter login credentials.
Username: labadmin
Domain  :
Password: ************
C:\Windows\system32>
```

```text
PS> Test-AzNetworkWatcherIPFlow ... -LocalPort 3389 -RemoteIPAddress 203.0.113.77
Access RuleName
------ --------
Allow  securityRules/Vendor-Support-RDP        <- before the fix
Deny   defaultSecurityRules/DenyAllInBound      <- after the fix
```

## 11. Troubleshooting Scenarios

Solve the tickets first. The answer key is collapsed.

<details><summary>Answer key — Fault 1: static IP and DNS typed inside Windows on vm-fs01</summary>

*Evidence:* boot diagnostics screenshot shows a normal logon screen; Run Command hangs; from the serial console `ipconfig /all` shows 10.20.1.99, DHCP disabled, DNS 10.20.1.5, while the NIC resource says 10.20.1.30. Azure only forwards traffic for the IP assigned to the NIC.
*Fix (SAC → cmd → powershell):* `Get-NetAdapter`, then `Set-NetIPInterface -InterfaceAlias <name> -Dhcp Enabled; Remove-NetRoute -InterfaceAlias <name> -DestinationPrefix 0.0.0.0/0 -Confirm:$false; Set-DnsClientServerAddress -InterfaceAlias <name> -ResetServerAddresses; ipconfig /renew`; delete the task `schtasks /Delete /TN LabFault1 /F`. Alternative: portal *Reset configuration*.
*Prevention:* addresses only on the NIC resource; policy/runbook review for guest network changes.

</details>

<details><summary>Answer key — Fault 2: outbound firewall rule blocks 168.63.129.16 on vm-mgmt01</summary>

*Evidence:* VM agent *Not Ready*; Run Command and extensions time out; the VM itself answers on the network (`Test-NetConnection 10.20.1.40 -Port 3389` from vm-fs01 after fault 1 is fixed). In SAC: `netsh advfirewall firewall show rule name="Corp hardening - block metadata"`.
*Fix:* `Remove-NetFirewallRule -DisplayName 'Corp hardening - block metadata'; Restart-Service WindowsAzureGuestAgent`; delete task `LabFault2`. 168.63.129.16 provides DHCP, DNS, health probes and the agent channel and must stay reachable.

</details>

<details><summary>Answer key — Fault 3: data disk offline, SAN policy OfflineAll</summary>

*Evidence:* `Get-Disk` shows disk 2 `Offline`, `Get-StorageSetting` → `NewDiskPolicy OfflineAll`; Azure shows the disk attached on LUN 0 (so it is a guest problem).
*Fix:* `Set-Disk -Number 2 -IsOffline $false; Set-Disk -Number 2 -IsReadOnly $false; Set-StorageSetting -NewDiskPolicy OfflineShared` — Windows Server's default, which brings non-shared disks such as Azure data disks online automatically.

</details>

<details><summary>Answer key — Fault 4: resize to a size with a temp disk</summary>

`Standard_B2s_v2` has no local temp disk, `Standard_D2ds_v5` has one; Azure does not allow a Windows VM to move between the two categories. Supported path: move `pagefile.sys` to C: if needed, snapshot the OS (and data) disks, create disks from the snapshots, create a new VM of the target size from them (same zone, same security type), test, then retire the old VM. A temp disk is also non-persistent — explain to Finance what may be stored there (tempdb-style scratch data only).

</details>

<details><summary>Answer key — Fault 5: RDP open to the Internet</summary>

*Evidence:* effective rules on `nic-vm-fs01` list `Vendor-Support-RDP` (priority 110, source Internet, 3389); IP flow verify from any public address returns *Allow*.
*Fix:* remove the rule; access through Bastion. If direct access is still needed, enable JIT (Defender for Servers P2) **after** removing the rule, because JIT does not override pre-existing allow rules. Consider removing the public IP entirely (`$nic.IpConfigurations[0].PublicIpAddress = $null`).

</details>

<details><summary>Answer key — Fault 6: AzureBastionSubnet is /27</summary>

*Evidence:* Bastion Basic deployment fails with a subnet-size validation error; `Get-AzVirtualNetworkSubnetConfig -Name AzureBastionSubnet` → 10.20.250.0/27.
*Fix:* the subnet is empty, so remove and recreate it: `Remove-AzVirtualNetworkSubnetConfig -Name AzureBastionSubnet -VirtualNetwork $vnet | Set-AzVirtualNetwork`; add `10.20.250.0/26`; create a Standard static public IP and `New-AzBastion … -Sku Basic`. (The Developer SKU needs no subnet but is single-session and region-limited.)

</details>

<details><summary>Answer key — Fault 7: disk created in another zone</summary>

*Evidence:* attach fails with a zone mismatch error; `Get-AzDisk -Name datadisk-vm-fs01-01` shows `Zones {2}` while vm-fs01 is in zone 1. Zonal disks attach only to VMs in the same zone.
*Fix:* snapshot the disk (`New-AzSnapshotConfig -SourceUri <id> -CreateOption Copy -Incremental`), create `datadisk-vm-fs01-01z1` from it with `-Zone 1`, attach on LUN 1, initialize; delete the wrong disk and snapshot. (ZRS disks can attach in any zone of the region, where supported.)

</details>

## 12. Final Solution

- vm-fs01: DHCP in the guest (10.20.1.30 from the NIC), F: online, second disk in zone 1 on LUN 1, no Internet RDP rule (ideally no public IP), reached via Bastion.
- vm-mgmt01: firewall rule removed, VM agent Ready.
- vnet-lab: `AzureBastionSubnet` 10.20.250.0/26 with Bastion Basic.
- Ticket 4 answered with the snapshot-based rebuild procedure.
- Baseline template: [main.bicep](scripts/main.bicep); fault injector: [Invoke-LabFaults.ps1](scripts/Invoke-LabFaults.ps1).

## 13. Lessons Learned

- Keep a console path that does not depend on the network: boot diagnostics + serial console with a working local account.
- Never configure IP or DNS inside an Azure guest, and never block 168.63.129.16.
- "Disk attached in Azure but missing in Windows" is a guest problem (offline/RAW/SAN policy); "cannot attach" is an Azure problem (zone, LUN, size limits).
- Resizes have hard platform rules; read the error, then plan a rebuild from snapshots rather than forcing it.
- Audit NSGs with effective rules and IP flow verify; remove standing management-port rules before relying on JIT.
- Bastion needs a /26 `AzureBastionSubnet` (Basic and above); fix the subnet while it is still empty.

## 14. Cleanup and Reset

1. Delete everything, including Bastion, public IPs, snapshots and wrong-zone disks: `Remove-AzResourceGroup -Name rg-lab-0603-05 -Force`.
2. If you enabled Defender for Servers P2 for fault 5: `Set-AzSecurityPricing -Name VirtualMachines -PricingTier Free`.
3. Verify: `Get-AzResource -TagName lab -TagValue win-lab-06-03-05` returns nothing.
4. To repeat, run Task 1 and Task 2 again (the baseline is recreated from the template).
