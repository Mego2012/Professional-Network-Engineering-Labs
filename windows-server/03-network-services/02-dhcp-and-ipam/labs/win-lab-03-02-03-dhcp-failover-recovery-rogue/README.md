# Lab 03-02-03 — DHCP Failover State Recovery, Partner Rebuild and Rogue DHCP Containment

| Item | Value |
|---|---|
| Lab ID | `win-lab-03-02-03-dhcp-failover-recovery-rogue` |
| Track / Module | Windows Server — [03-02 DHCP and IPAM](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — failure handling and multi-fault troubleshooting |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | GNS3, EVE-NG, CML (not CML-Free: 7 nodes), Hyper-V/VMware for the Windows VMs bridged to the emulator |
| Requirements | Windows Server 2022/2025 evaluation (180-day, free) x3; Windows 11 Enterprise evaluation (90-day, free); Cisco IOSv 15.9 x2 and IOSvL2 15.2 (CML licence or own images) — details in section 3 |
| Exam mapping | Modern: AZ-802 "Implement high availability for DHCP", troubleshoot connectivity (confirm on learn.microsoft.com); Legacy: MCSA 70-741 DHCP failover |
| Scope | Modern — Windows Server 2022/2025, Cisco IOS 15.x |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Explain and observe the DHCP failover state machine (NORMAL → COMMUNICATION-INTERRUPTED → PARTNER-DOWN → RECOVER → NORMAL) and the role of MCLT.
- Keep clients served while a partner is down, decide when to force PARTNER-DOWN, and recover cleanly when the partner returns.
- Rebuild a permanently failed partner from an `Export-DhcpServer` backup and re-create the relationship.
- Find and fix configuration drift (reservations, options) and time skew between partners.
- Locate a rogue DHCP server from the client and the switch, contain it, and prevent recurrence with **DHCP snooping** without breaking the legitimate relay.

## 2. Scenario

Builds on the failover pair from lab [03-02](../win-lab-03-02-dhcp-failover/README.md) (relationship `DHCP01-DHCP02`,
load balance 50/50, scope 10.0.10.0/24, MCLT 1 hour). During a single bad week at Corp Example:

- Monday: SRV-DHCP01 crashes. Helpdesk reports that *some* new laptops get no address after a few hours.
- Tuesday: SRV-DHCP01 is declared dead and must be rebuilt.
- Wednesday: the printer on floor 1 sometimes changes address.
- Thursday: users on desk ports get gateway 10.0.10.254 and cannot reach anything.
- Friday: after someone "enabled DHCP snooping", **nobody** on VLAN 10 gets an address.

You work through the week in order. Each day is one task; the root causes are in section 11.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS, domain time source | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| SRV-DHCP01 / SRV-DHCP02 | Failover partners | Windows Server 2022/2025 | 2 / 2 GB | 2 |
| R1 | Router-on-a-stick, `ip helper-address` to both partners | Cisco IOSv 15.9 | 1 / 512 MB | 1 |
| SW1 | Access switch, DHCP snooping | Cisco IOSvL2 15.2 | 1 / 768 MB | 1 |
| CL01 | DHCP client in VLAN 10 | Windows 11 Pro/Enterprise | 2 / 4 GB | 1 |
| ROGUE | Unauthorized "home router" DHCP server | Cisco IOSv 15.9 | 1 / 512 MB | 1 |

Prerequisite: lab 03-02 completed (both servers authorized, relationship `DHCP01-DHCP02` for 10.0.10.0, reservation `PRN-FLOOR1` 10.0.10.60).
Take checkpoints `pre-lab-03-02-03` on all Windows VMs.

**Requirements (lab.yaml `requirements`):**

- Windows Server 2022 or 2025 evaluation (180-day, free from the Microsoft Evaluation Center) or licensed media, 3 VMs
- Windows 11 Enterprise evaluation (90-day, free) or Windows 11 Pro/Enterprise licence
- Cisco IOSv 15.9 x2 (CML reference platform image or own licensed image; CML-Free substitutes IOL-XE)
- Cisco IOSvL2 15.2 (CML reference platform image or own image; CML-Free substitutes IOL-L2) for DHCP snooping
- Emulator: GNS3 2.2 (free), EVE-NG Community (free) or CML 2.x — **7 nodes exceed the CML-Free 5-node limit**

## 4. Topology

```mermaid
flowchart TB
    R1["R1 (IOSv)<br/>Gi0/0.10 10.0.10.1 helper .21/.22<br/>Gi0/0.100 10.0.100.1"]
    SW1["SW1 (IOSvL2)<br/>Vlan100 10.0.100.2<br/>DHCP snooping VLAN 10"]
    DC01["DC01<br/>10.0.100.10"]
    D1["SRV-DHCP01<br/>10.0.100.21"]
    D2["SRV-DHCP02<br/>10.0.100.22"]
    CL01["CL01<br/>VLAN 10 DHCP"]
    ROGUE["ROGUE (IOSv)<br/>Gi0/0 10.0.10.254<br/>ip dhcp pool"]
    R1 -- "Gi0/0 ↔ Gi0/0 trunk 10,100 (native 999) — trusted" --- SW1
    SW1 -- "Gi0/1 VLAN 100" --- DC01
    SW1 -- "Gi0/2 VLAN 100" --- D1
    SW1 -- "Gi0/3 VLAN 100" --- D2
    SW1 -- "Gi1/0 VLAN 10 — untrusted" --- CL01
    SW1 -- "Gi1/1 VLAN 10 — untrusted" --- ROGUE
    D1 <-. "failover TCP 647, MCLT 1 h" .-> D2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi0/0.10 | 10.0.10.1/24 | USERS gateway, helpers 10.0.100.21 and 10.0.100.22 |
| R1 | Gi0/0.100 | 10.0.100.1/24 | SERVERS gateway |
| SW1 | Vlan100 | 10.0.100.2/24 | Management |
| DC01 | Ethernet | 10.0.100.10/24 | DC, DNS, time source |
| SRV-DHCP01 | Ethernet | 10.0.100.21/24 | Partner A |
| SRV-DHCP02 | Ethernet | 10.0.100.22/24 | Partner B |
| CL01 | Ethernet | DHCP 10.0.10.50–.254 | Client |
| PRN-FLOOR1 (reservation) | — | 10.0.10.60 | Printer reservation (no node; also test with CL01's MAC if you wish) |
| ROGUE | Gi0/0 | 10.0.10.254/24 | Rogue DHCP (pool 10.0.10.0/24, gateway .254) |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | SW1 ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | Gi1/0 (CL01), Gi1/1 (desk port — ROGUE, later quarantined) |
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 | Gi0/1–Gi0/3 |
| 666 | BLACKHOLE | — | — | Gi1/1 after containment, Gi1/2–Gi1/3 |
| 999 | NATIVE-UNUSED | — | — | Trunk native VLAN Gi0/0 |

## 7. Configuration Files

| File | Device | Purpose |
|---|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg) / [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Router-on-a-stick and relay (unchanged by the lab) |
| [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | SW1 | Starting point: no snooping, Gi1/1 is a normal desk port |
| [configs/final/SW1.cfg](configs/final/SW1.cfg) | SW1 | Snooping on VLAN 10, trusted trunk, rate limits, option 82 insertion off, rogue port quarantined |
| [configs/initial/ROGUE.cfg](configs/initial/ROGUE.cfg) / [configs/final/ROGUE.cfg](configs/final/ROGUE.cfg) | ROGUE | Fault: IOS DHCP pool / removed from service |
| [scripts/Get-DhcpFailoverHealth.ps1](scripts/Get-DhcpFailoverHealth.ps1) | Either partner | Read-only: state, MCLT, per-server free addresses, time offset, reservation/option drift |
| [scripts/Restore-DhcpFailoverPartner.ps1](scripts/Restore-DhcpFailoverPartner.ps1) | Survivor / rebuilt server | Export, PARTNER-DOWN, remove relationship, import onto a rebuilt server, re-create failover |
| [scripts/Invoke-DhcpFailoverFault.ps1](scripts/Invoke-DhcpFailoverFault.ps1) | SRV-DHCP01 / 02 | Injects the reservation drift and time skew faults |

## 8. Implementation Steps

**Task 0 — Baseline.** Load the *initial* configs on R1, SW1 and ROGUE but keep ROGUE's Gi0/0 shut for now (`interface Gi0/0` / `shutdown`).
On SRV-DHCP01 run `.\Get-DhcpFailoverHealth.ps1 -PartnerServer srv-dhcp02.corp.example.com` and save the output: state `Normal`,
times within a second, no drift.

**Task 1 (Monday) — Partner down, communication interrupted.**

1. Turn SRV-DHCP01 off (`Stop-VM SRV-DHCP01 -TurnOff` on the host).
2. On SRV-DHCP02: `Get-DhcpServerv4Failover -Name DHCP01-DHCP02 | Format-List State,Mode,MaxClientLeadTime,AutoStateTransition,StateSwitchInterval`.
   State becomes **CommunicationInterrupted**. In this state SRV-DHCP02 renews any existing lease but issues new leases
   only from **its own** half of the free pool (`Get-DhcpServerv4ScopeStatistics -Failover` shows `AddressesFreeOnThisServer`).
3. Decide: the outage will last hours. Force the transition instead of waiting for `StateSwitchInterval`:

   ```powershell
   .\Restore-DhcpFailoverPartner.ps1 -Action PartnerDown -WhatIf
   .\Restore-DhcpFailoverPartner.ps1 -Action PartnerDown
   ```

   SRV-DHCP02 enters **PartnerDown**. It can use the partner's free addresses only after MCLT (1 hour) has passed — the
   safety margin that guarantees the dead partner cannot have promised those addresses to anyone.
4. Start SRV-DHCP01 again and watch both servers: **Recover** / **RecoverWait** → **RecoverDone** → **Normal**
   (`Get-DhcpServerv4Failover` every few minutes; the recovering server re-learns lease state from its partner before serving).

**Task 2 (Tuesday) — Rebuild a dead partner.**

```powershell
# On the survivor (SRV-DHCP02): back up, then remove the relationship so it owns the whole scope
.\Restore-DhcpFailoverPartner.ps1 -Action Export -BackupPath C:\DhcpBackup\dhcp02.xml
.\Restore-DhcpFailoverPartner.ps1 -Action RemoveRelationship -WhatIf
.\Restore-DhcpFailoverPartner.ps1 -Action RemoveRelationship
# Revert SRV-DHCP01 to a clean checkpoint (or reinstall), install DHCP, authorize it, then on SRV-DHCP02:
.\Restore-DhcpFailoverPartner.ps1 -Action CreateRelationship -PartnerServer srv-dhcp01.corp.example.com
```

`CreateRelationship` prompts for the shared secret (`Read-Host -AsSecureString`) and replicates the scope, options and
reservations to the new partner — there is no need to import the scope there first. Keep the export as the
migration/DR artefact (`Import-DhcpServer -File … -BackupPath … -Leases` restores a server from it).

**Task 3 (Wednesday) — Reservation drift.** Run `.\Invoke-DhcpFailoverFault.ps1 -Fault ReservationDrift` on SRV-DHCP01, then
investigate the printer ticket with `Get-DhcpFailoverHealth.ps1` (section 11, Fault B).

**Task 4 (Thursday) — Rogue DHCP.** `no shutdown` on ROGUE Gi0/0, then on CL01 `ipconfig /release; ipconfig /renew`.
Find it from both ends:

```powershell
# CL01: who answered?
Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled = TRUE' | Select-Object DHCPServer, DefaultIPGateway
```

```text
SW1# show mac address-table address <MAC of 10.0.10.254 from 'arp -a' on CL01>
SW1# show interfaces GigabitEthernet1/1 description
```

Contain: shut and quarantine Gi1/1 (VLAN 666), then prevent recurrence with snooping — apply the snooping block of
[configs/final/SW1.cfg](configs/final/SW1.cfg) **but deliberately leave out** `no ip dhcp snooping information option` first, to experience Friday's ticket.

**Task 5 (Friday) — Snooping breaks the relay.** CL01 gets no address at all. Diagnose with
`show ip dhcp snooping statistics` / `show ip dhcp snooping binding` on SW1 and `debug ip dhcp server packet` on R1, then fix (Fault D).

**Task 6 — Time skew.** Run `.\Invoke-DhcpFailoverFault.ps1 -Fault TimeSkew` on SRV-DHCP02 and fix it (Fault C).

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| Failover state | `Get-DhcpServerv4Failover -Name DHCP01-DHCP02` on both | `State Normal`, same Mode/MCLT on both |
| Pool split | `Get-DhcpServerv4ScopeStatistics -ScopeId 10.0.10.0 -Failover` | Free addresses on this server and on the partner |
| No drift | `.\Get-DhcpFailoverHealth.ps1 -PartnerServer <partner>` | Reservations and option values identical; time offset < 1 s |
| Backup present | `Test-Path C:\DhcpBackup\dhcp02.xml` | Rebuild artefact available |
| Snooping | `show ip dhcp snooping` | Enabled on VLAN 10, Gi0/0 trusted, option 82 insertion disabled |
| Bindings | `show ip dhcp snooping binding` | CL01 MAC bound to 10.0.10.x on Gi1/0 |
| Rogue contained | `show interfaces status` | Gi1/1 disabled in VLAN 666 |
| Client | `ipconfig /all` on CL01 | DHCP Server 10.0.100.21 or .22, gateway 10.0.10.1 |

## 10. Expected Output

Representative output; counters, MACs and times will differ.

```text
PS C:\> Get-DhcpServerv4Failover -Name DHCP01-DHCP02 | Format-List Name,PartnerServer,Mode,State,MaxClientLeadTime   # SRV-DHCP02, Task 1

Name              : DHCP01-DHCP02
PartnerServer     : srv-dhcp01.corp.example.com
Mode              : LoadBalance
State             : CommunicationInterrupted
MaxClientLeadTime : 01:00:00
```

```text
PS C:\> Get-DhcpServerv4ScopeStatistics -ScopeId 10.0.10.0 -Failover

ScopeId    Free  InUse  PercentageInUse  AddressesFreeOnThisServer  AddressesFreeOnPartnerServer
-------    ----  -----  ---------------  -------------------------  ----------------------------
10.0.10.0  198   6      2.94             99                         99
```

```text
SW1# show ip dhcp snooping
Switch DHCP snooping is enabled
DHCP snooping is configured on following VLANs:
10
Insertion of option 82 is disabled
Interface                  Trusted    Allow option    Rate limit (pps)
-----------------------    -------    ------------    ----------------
GigabitEthernet0/0         yes        yes             unlimited
GigabitEthernet1/0         no         no              15
GigabitEthernet1/1         no         no              15
```

```text
PS C:\> .\Get-DhcpFailoverHealth.ps1 -PartnerServer srv-dhcp02.corp.example.com   # after Task 3, before fixing

Check                    Result Detail
-----                    ------ ------
Failover state           Pass   Normal / Normal
Time offset to partner   Pass   +0.0021s
Reservations identical   Fail   only on srv-dhcp01: 10.0.10.61 (PRN-FLOOR1-NEW)
Scope options identical  Pass   003,006,015
```

## 11. Troubleshooting Scenarios

**Fault A — New clients fail hours into a partner outage (Monday)**

- *Symptoms:* existing clients keep renewing; new clients get addresses for a while, then APIPA.
- *Diagnose:* `Get-DhcpServerv4Failover` = `CommunicationInterrupted`; `Get-DhcpServerv4ScopeStatistics -Failover` shows
  `AddressesFreeOnThisServer` near 0 while `AddressesFreeOnPartnerServer` is large; DHCP audit log shows event 14 (pool exhausted).
- *Root cause:* in COMMUNICATION-INTERRUPTED a server may only lease from its own free pool because the partner might be alive
  and leasing from its half. With `AutoStateTransition $false` (or a long `StateSwitchInterval`) the server never moves on by itself.
- *Fix:* `Set-DhcpServerv4Failover -Name DHCP01-DHCP02 -PartnerDown` (Restore-DhcpFailoverPartner.ps1 `-Action PartnerDown`), wait MCLT; long term set
  `-AutoStateTransition $true -StateSwitchInterval 01:00:00` so the survivor takes over automatically.

**Fault B — Printer changes address (reservation drift, Wednesday)**

- *Break it:* `Invoke-DhcpFailoverFault.ps1 -Fault ReservationDrift` on SRV-DHCP01 — the printer's reservation is moved to 10.0.10.61 on SRV-DHCP01 only.
- *Symptoms:* the printer gets .61 when SRV-DHCP01 answers and a dynamic address (or .60) when SRV-DHCP02 answers.
- *Diagnose:* `Get-DhcpServerv4Reservation -ScopeId 10.0.10.0 -ComputerName` each partner and compare; `Get-DhcpFailoverHealth.ps1` reports the difference.
- *Root cause:* failover replicates **leases** automatically, but configuration (reservations, options, policies) only when an admin
  replicates it. Editing on one partner without replication causes drift.
- *Fix:* decide which server is correct, then `Invoke-DhcpServerv4FailoverReplication -Name DHCP01-DHCP02 -Force` from it. Make
  replication part of every change (or use `-ScopeId` replication after each edit).

**Fault C — Failover cannot synchronise (time skew)**

- *Break it:* `Invoke-DhcpFailoverFault.ps1 -Fault TimeSkew` on SRV-DHCP02 (stops W32Time and moves the clock forward 5 minutes).
- *Symptoms:* the relationship drops to `CommunicationInterrupted` although both servers ping each other and TCP 647 is open;
  the DHCP Server operational log (*Microsoft-Windows-DHCP Server Events/Admin*) reports failover time-synchronisation errors.
- *Diagnose:* `w32tm /stripchart /computer:srv-dhcp01.corp.example.com /samples:3 /dataonly` shows a 300 s offset; `Get-DhcpFailoverHealth.ps1` time check fails.
- *Root cause:* the failover protocol requires partner clocks within one minute, because lease times are exchanged as absolute times.
- *Fix:* `Start-Service W32Time; w32tm /resync /force`; confirm the domain hierarchy (`w32tm /query /source` = a DC).

**Fault D — Rogue DHCP and the snooping side effect (Thursday/Friday)**

- *Symptoms (rogue):* clients get 10.0.10.x with gateway/DNS 10.0.10.254 and 1-hour leases; `DHCPServer` on CL01 = 10.0.10.254.
- *Diagnose:* `ipconfig /all`; SW1 `show mac address-table address <mac>` → Gi1/1; Windows DHCP servers do not see it (rogue detection in Windows applies only to Windows DHCP servers in AD).
- *Fix (containment):* shut Gi1/1, move it to VLAN 666; enable `ip dhcp snooping` with the trunk trusted.
- *Symptoms (side effect):* after enabling snooping nobody gets an address; `show ip dhcp snooping statistics` shows packets forwarded,
  R1 `debug ip dhcp server packet` shows the relay discarding DISCOVERs that carry option 82 with giaddr 0.0.0.0 (*inconsistent relay information*).
- *Root cause:* by default the snooping switch inserts option 82 but leaves giaddr empty; an IOS relay drops such packets received on an untrusted interface.
- *Fix:* `no ip dhcp snooping information option` on SW1 (as in the final config), or `ip dhcp relay information trust-all` on R1 if you need option 82.

## 12. Final Solution

- **SRV-DHCP01/02:** relationship `DHCP01-DHCP02` re-created after the rebuild (load balance 50/50, MCLT 1 h, `AutoStateTransition $true`,
  `StateSwitchInterval 01:00:00`), identical reservations and options, time synchronised from the domain hierarchy, backup
  `C:\DhcpBackup\dhcp02.xml` — produced by [Restore-DhcpFailoverPartner.ps1](scripts/Restore-DhcpFailoverPartner.ps1) and checked by
  [Get-DhcpFailoverHealth.ps1](scripts/Get-DhcpFailoverHealth.ps1).
- **R1:** [configs/final/R1.cfg](configs/final/R1.cfg). **SW1:** [configs/final/SW1.cfg](configs/final/SW1.cfg). **ROGUE:** [configs/final/ROGUE.cfg](configs/final/ROGUE.cfg) (out of service).

## 13. Lessons Learned

- COMMUNICATION-INTERRUPTED is a safe but limited state; PARTNER-DOWN unlocks the whole pool only after MCLT. Know who is allowed to declare it.
- Failover replicates leases, not configuration. Every reservation/option change must be followed by failover replication.
- Partner clocks must agree within a minute — DHCP failover is a time service consumer.
- Keep `Export-DhcpServer` backups; rebuilding a partner is "remove relationship → reinstall → authorize → re-create relationship".
- Windows rogue detection only covers Windows servers. Network-level protection is DHCP snooping, and its option-82 default must be aligned with the relay.

References: Microsoft Learn — [DHCP failover overview](https://learn.microsoft.com/windows-server/networking/technologies/dhcp/dhcp-failover),
[Set-DhcpServerv4Failover](https://learn.microsoft.com/powershell/module/dhcpserver/set-dhcpserverv4failover); RFC 3046 (relay agent information option);
Cisco — DHCP snooping configuration guide (Catalyst IOS 15).

## 14. Cleanup and Reset

1. **Windows VMs:** revert `pre-lab-03-02-03` on SRV-DHCP01, SRV-DHCP02 and CL01 (`Restore-VMCheckpoint`). If you do not revert,
   make sure W32Time runs on SRV-DHCP02 (`Set-Service W32Time -StartupType Automatic; Start-Service W32Time; w32tm /resync`), the relationship
   is `Normal`, the reservation drift is replicated away, and delete `C:\DhcpBackup`.
2. **AD:** if you rebuilt SRV-DHCP01 under a new name, remove the stale authorization with `Remove-DhcpServerInDC -DnsName <old> -IPAddress <ip>`.
3. **Cisco nodes:** `write erase` and `reload` on R1, SW1 and ROGUE, or push `configs/initial` again with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs --configs initial`.
4. **Emulator project.** GNS3: delete in `python3 tools/gns3_launcher.py`; CML/EVE-NG: stop, wipe and delete the lab.
