# Lab 04-04-06 — Hyper-V Guest Access, Integration Services and Memory: Enhanced Session, PowerShell Direct, SSH Direct and Dynamic Memory Under Faults

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-04-06-hyperv-guest-access-integration-memory` |
| Track / Module | Windows Server — [04-04 Hyper-V](../../README.md) |
| Level | Intermediate (lab.yaml `level: intermediate`) — measured configuration plus five injected faults |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | Hyper-V (outer host), GNS3 (via tools/gns3_lab.py, bring-your-own Windows image), VMware Workstation with nested VT-x |
| Requirements | Windows Server 2025 evaluation; Ubuntu Server 24.04 (optional); nested HV01 with 8 GB static; baseline from [lab 04-04-02](../win-lab-04-04-02-hyperv-vm-management-basics/README.md); not CML-Free compatible |
| Exam mapping | Modern AZ-802 3.1.a, 3.1.b, 3.1.d, 3.1.e — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2025 Hyper-V |
| Validation status | Static review — not executed by the authors; outputs are representative |

## 1. Objective

- Compare the four guest-access paths (basic session, enhanced session, PowerShell Direct, SSH Direct) and prove which ones survive loss of guest networking.
- Read integration-service state from host **and** guest, and decide which to enable per workload.
- Size **dynamic memory** from measured demand (startup, minimum, maximum, buffer, weight) and change **static memory at run time**.
- Repair five injected faults using only the access path that still works.

## 2. Scenario

The application team reports that "the console is broken", files can't be copied to VM-APP01, Hyper-V Manager shows
no IP address for it, the VM is slow, and finally that it has dropped off the network. You have console access to HV01
only.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| LABHOST | Outer host | Windows Server 2025 / Windows 11 Pro | 4+ cores / 16 GB | 1 |
| HV01 | Nested Hyper-V host | Windows Server 2025 | 4 / 8 GB static | 1 |
| VM-APP01 | Windows guest | Windows Server 2025 gen 2 | 2 / dynamic | 1 |
| VM-LNX01 | Linux guest (optional) | Ubuntu Server 24.04 gen 2, Secure Boot template *Microsoft UEFI Certificate Authority* | 1 / 1 GB | 1 |

## 4. Topology

```mermaid
flowchart LR
    ADM["Admin at HV01 console<br/>vmconnect / PowerShell"]
    subgraph HV01["HV01 10.0.100.61 — LAB-INT 10.0.150.1"]
        VB["VMBus / Hyper-V sockets"]
        APP["VM-APP01 10.0.150.11"]
        LNX["VM-LNX01 10.0.150.21"]
    end
    ADM -->|"basic / enhanced session"| VB
    ADM -->|"PowerShell Direct (-VMName)"| VB
    ADM -->|"hvc ssh"| VB
    VB --> APP
    VB --> LNX
    ADM -.->|"WinRM 5985 over LAB-INT"| APP
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Notes |
|---|---|---|---|
| HV01 | vEthernet (LAB-EXT) | 10.0.100.61/24 | Management |
| HV01 | vEthernet (LAB-INT) | 10.0.150.1/24 | Internal switch |
| VM-APP01 | Ethernet | 10.0.150.11/24 | Static; no DHCP server on LAB-INT |
| VM-LNX01 | eth0 | 10.0.150.21/24 | Static (netplan) |

## 6. VLAN Table

| VLAN | Subnet | Notes |
|---|---|---|
| 100 (access on LABHOST) | 10.0.100.0/24 | HV01 management |
| untagged inside HV01 | 10.0.150.0/24 | LAB-INT |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabGuestFaults.ps1](scripts/Invoke-LabGuestFaults.ps1) | HV01 | Injects faults 1–5 (do not read before solving) |

## 8. Implementation Steps

**Task 1 — Access matrix (healthy).** Fill in a table: path | works with guest network? | works before sign-in? | file copy?

```powershell
Set-VMHost -EnableEnhancedSessionMode $true
vmconnect.exe localhost VM-APP01                                     # try View > Enhanced session on/off
$c = Get-Credential -Message 'VM-APP01 local administrator'
Invoke-Command -VMName VM-APP01 -Credential $c -ScriptBlock { hostname; Get-Service TermService, vmicvmsession | ft Name, Status, StartType }
$s = New-PSSession -VMName VM-APP01 -Credential $c; Copy-Item C:\Windows\System32\drivers\etc\hosts -Destination C:\Temp\ -ToSession $s; Remove-PSSession $s
hvc ssh labadmin@VM-LNX01                                            # optional, needs SSH Direct set up in the guest
```

**Task 2 — Integration services baseline.**

```powershell
Get-VMIntegrationService -VMName VM-APP01 | Format-Table Name, Enabled, PrimaryStatusDescription
Invoke-Command -VMName VM-APP01 -Credential $c -ScriptBlock { Get-Service vmic* | ft Name, Status, StartType }
Enable-VMIntegrationService -VMName VM-APP01 -Name 'Guest Service Interface'
Copy-VMFile -Name VM-APP01 -SourcePath C:\Windows\win.ini -DestinationPath C:\Temp\win.ini -CreateFullPath -FileSource Host
Disable-VMIntegrationService -VMName VM-APP01 -Name 'Guest Service Interface'
```

Write down which services you would turn off for a domain controller (time provider in the guest), a VM with strict
data-in policies (Guest Service Interface), and a clustered VM (none of Heartbeat/Shutdown/VSS).

**Task 3 — Measure and size memory.** Run a load in the guest (for example `Invoke-Command … { $a = 1..30 | % { New-Object byte[] (64MB) }; Start-Sleep 120 }`) and watch:

```powershell
Get-VM VM-APP01 | Format-Table Name, DynamicMemoryEnabled, MemoryAssigned, MemoryDemand, MemoryStatus
Get-Counter '\Hyper-V Dynamic Memory VM(VM-APP01)\Average Pressure' -SampleInterval 5 -MaxSamples 6
```

Set: startup 1 GB, minimum 512 MB, maximum ≥ peak demand + 20 %, buffer 20 %, weight 50. Then switch a copy of the VM
to **static** memory and resize it while running (`Set-VMMemory -StartupBytes` on a running gen 2 Windows Server 2016+
guest; reducing below what the guest uses is refused).

**Task 4 — Inject.** Checkpoint VM-APP01 (*Before-Faults*), then `.\Invoke-LabGuestFaults.ps1 -Fault All`.

**Task 5 — Solve the tickets** in this order: *console*, *file copy*, *no IP shown in Hyper-V Manager*, *slow*, *off the
network*. For each, record symptom → evidence → cause → fix.

## 9. Verification

| # | Criterion | Measure |
|---|---|---|
| 1 | Enhanced session available (host policy on, TermService Automatic/Running) | VMConnect; `Get-VMHost`; `Get-Service TermService` |
| 2 | `Copy-VMFile` succeeds, then Guest Service Interface is disabled again | Task 2 command |
| 3 | Heartbeat and KVP `OK`; Hyper-V Manager shows the guest's IP | `Get-VMIntegrationService`; `Get-VMNetworkAdapter VM-APP01 \| ft IPAddresses` |
| 4 | Average Pressure < 100 under the Task 3 load; maximum ≥ measured peak + 20 % | `Get-VM`, counter |
| 5 | VM-APP01 has 10.0.150.11 again and `Invoke-Command -VMName` works | PowerShell Direct; `Test-NetConnection 10.0.150.11` |

## 10. Expected Output

Representative output while faults are active.

```text
PS HV01> Get-VMIntegrationService -VMName VM-APP01 | ft Name, Enabled, PrimaryStatusDescription
Name                    Enabled PrimaryStatusDescription
----                    ------- ------------------------
Guest Service Interface False
Heartbeat               False
Key-Value Pair Exchange False
Shutdown                True    OK
Time Synchronization    True    OK
VSS                     True    OK

PS HV01> Invoke-Command -VMName VM-APP01 -Credential $c -ScriptBlock { hostname }
Invoke-Command: An error has occurred which Windows PowerShell cannot handle. A remote session might have ended.
```

## 11. Troubleshooting Scenarios

Work out each fault before opening its key.

<details><summary>Fault 1 — no enhanced session</summary>

Two layers: `Get-VMHost | fl EnableEnhancedSessionMode` is False (host policy), and in the guest `TermService` is Disabled. Fix both: `Set-VMHost -EnableEnhancedSessionMode $true`; via PowerShell Direct (before fault 5 is fixed use the basic session) `Set-Service TermService -StartupType Manual; Start-Service TermService`. RDP over the network is not needed — the firewall is irrelevant here.

</details>

<details><summary>Fault 2 — Copy-VMFile fails</summary>

Guest Service Interface is disabled on the host **and** `vmicguestinterface` is Disabled in the guest, so enabling it on the host alone still fails (`PrimaryStatusDescription` shows *No Contact*). Set the guest service back to Manual, enable on the host, copy, disable on the host again.

</details>

<details><summary>Fault 3 — no IP / heartbeat in Hyper-V Manager</summary>

Heartbeat and Key-Value Pair Exchange are disabled on the host: Hyper-V Manager shows no IP addresses or OS info (KVP), and a cluster would not detect a hung guest (Heartbeat). `Enable-VMIntegrationService -VMName VM-APP01 -Name Heartbeat, 'Key-Value Pair Exchange'`.

</details>

<details><summary>Fault 4 — VM is slow</summary>

Dynamic memory with startup 512 MB, maximum 768 MB, buffer 5 % and weight 10: `MemoryStatus` shows *Warning*/low, Average Pressure above 100 and the guest pages heavily. Raise the maximum above the measured demand, buffer 20 %, weight back to 50 (maximum can be raised while running; reducing minimum/startup needs the VM off in some cases).

</details>

<details><summary>Fault 5 — off the network, PowerShell Direct fails</summary>

The guest lost its static IPv4 (DHCP enabled, no DHCP server → APIPA 169.254.x.x) and `vmicvmsession` is Disabled, so PowerShell Direct fails. Use the **basic** VMConnect session (works without network, RDS or integration services): set the service to Manual, restore `New-NetIPAddress -IPAddress 10.0.150.11 -PrefixLength 24 -DefaultGateway 10.0.150.1`, then confirm PowerShell Direct works.

</details>

## 12. Final Solution

Host: Enhanced Session policy on. VM-APP01: TermService Manual/Running, Guest Service Interface disabled on the host
(enabled only for copies), Heartbeat/KVP/Shutdown/Time/VSS enabled, dynamic memory 1 GB startup / 512 MB min / max ≥ peak
+ 20 % / buffer 20 % / weight 50, static IP 10.0.150.11, `vmicvmsession` Manual.

## 13. Lessons Learned

- The basic session is the access path of last resort: no network, no RDS and no integration services needed.
- Enhanced session and PowerShell Direct need no guest network, but each depends on a specific guest service.
- Integration services have a host switch and a guest service; check both columns of `Get-VMIntegrationService`.
- Size dynamic memory from measured demand and pressure, not from guesses; weight only matters under contention.

## 14. Cleanup and Reset

1. Apply the *Before-Faults* checkpoint of VM-APP01 or fix all faults; then `Remove-VMSnapshot -VMName VM-APP01 -Name Before-Faults`.
2. Remove the static-memory copy VM from Task 3 (`Remove-VM`, delete its folder).
3. Leave Enhanced Session policy as your organization prefers (default off on Windows Server).
