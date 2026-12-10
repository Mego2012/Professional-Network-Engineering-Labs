# Lab 03-04-03 — Windows Firewall Outage Hunt: Network Profiles, Rule Scope, Block Precedence, IPsec Requirements and Outbound Filtering

| Item | Value |
|---|---|
| Lab ID | `win-lab-03-04-03-firewall-outage-hunt` |
| Track / Module | Windows Server — [03-04 Windows Firewall](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — six-fault troubleshooting exercise across GPO, local store and IPsec |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | GNS3, EVE-NG, CML (fits CML-Free: 5 nodes), Hyper-V or VMware Workstation |
| Requirements | Windows Server 2022/2025 evaluation (180-day, free) x3; Windows 11 Enterprise evaluation (90-day, free) — details in section 3 |
| Exam mapping | Modern: AZ-802 "Manage Windows Firewall", "Manage connection security rules", "Troubleshoot connectivity issues" (confirm on learn.microsoft.com); Legacy: MCSA 70-740/70-741 firewall objectives |
| Scope | Modern — Windows Server 2022/2025, Windows 11 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Read the **effective** firewall policy (`-PolicyStore ActiveStore`) and tell apart rules from GPOs and from the local store (`PolicyStoreSource`).
- Explain rule-evaluation order: connection security (IPsec) requirements first, then **explicit block beats allow**, then allow rules, then the profile default.
- Diagnose six independent faults: wrong network profile, mis-scoped allow rule, a block rule from another GPO, an IPsec `Require` rule without a peer, an outbound default block and disabled logging.
- Use evidence instead of guessing: `pfirewall.log`, Security events 5152/5157, the Firewall operational log, `Get-NetIPsecMainModeSA`, `Get-NetConnectionProfile`, `gpresult`.

## 2. Scenario

Corp Example's "server hardening sprint" was deployed on Friday. On Monday:

1. Users on CL01 cannot open the intranet site `http://srv-web01.corp.example.com:8080` (connection times out).
2. `\\SRV-FS01\AppData` is unreachable from CL01 **and** from SRV-WEB01; ping to SRV-FS01 still works.
3. SRV-WEB01 cannot reach the file share even from its own console, and `gpupdate` on SRV-WEB01 is slow or fails.
4. Nobody can prove what is being dropped: `pfirewall.log` stopped growing on all servers.

Ping works everywhere, so "the network is fine" — the firewall team owns the outage. Restore the application paths without disabling the firewall on any machine.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS, GPO management | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| SRV-FS01 | File server, share `AppData` | Windows Server 2022/2025 | 2 / 2 GB | 1 |
| SRV-WEB01 | IIS site `Intranet` on TCP 8080 | Windows Server 2022/2025 | 2 / 2 GB | 1 |
| CL01 | Domain client | Windows 11 Pro/Enterprise | 2 / 4 GB | 1 |
| LAB-SW | Server/client segment | Hyper-V private switch / unmanaged switch | — | 1 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2022 or 2025 evaluation (180-day, free from the Microsoft Evaluation Center) or licensed media, 3 VMs.
- Windows 11 Enterprise evaluation (90-day, free) or a Windows 11 Pro/Enterprise licence.
- Emulator or hypervisor: GNS3 2.2 (free), EVE-NG Community (free), CML 2.x (5 nodes, fits CML-Free), Hyper-V or VMware Workstation.

No Cisco image is needed; the faults are entirely host-side. Take a checkpoint named `baseline` of every VM after step 8.3.

## 4. Topology

```text
                     LAB-SW  10.0.100.0/24
   ┌──────────────┬─────────┴────┬───────────────┐
 DC01           SRV-FS01       SRV-WEB01        CL01
 .10            .40            .80 (TCP 8080)   .50
 GPO: FW-Hunt-Baseline (OU=Servers)   [+ SEC-Hardening-Servers after fault injection]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | — | 127.0.0.1 |
| SRV-FS01 | Ethernet | 10.0.100.40/24 | — | 10.0.100.10 |
| SRV-WEB01 | Ethernet | 10.0.100.80/24 | — | 10.0.100.10 |
| CL01 | Ethernet | 10.0.100.50/24 | — | 10.0.100.10 |

Domain: `corp.example.com`. `192.0.2.53` (RFC 5737) appears only as the wrong DNS server injected by a fault.

## 6. VLAN Table

| VLAN | Name | Subnet | Members |
|---|---|---|---|
| — (untagged) | LAB | 10.0.100.0/24 | All four VMs on LAB-SW |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Initialize-FirewallHuntBaseline.ps1](scripts/Initialize-FirewallHuntBaseline.ps1) | DC01 (`-Role DC`), SRV-FS01 (`-Role FileServer`), SRV-WEB01 (`-Role WebServer`) | Healthy baseline: OU, GPO `FW-Hunt-Baseline`, share, IIS site, local allow rules, WFP auditing |
| [scripts/Invoke-FirewallOutageFault.ps1](scripts/Invoke-FirewallOutageFault.ps1) | DC01, SRV-FS01, SRV-WEB01 (`-Fault All`) | Injects the faults that belong to the local computer — **answer key, do not read before the hunt** |
| [scripts/Get-FirewallHuntDiagnostics.ps1](scripts/Get-FirewallHuntDiagnostics.ps1) | CL01 (`-Matrix`), any server (`-Port 445` / `-Port 8080`) | Read-only evidence: profile, effective rules, IPsec, events |

## 8. Implementation Steps

### 8.1 Build the domain

1. Install DC01 with AD DS/DNS for `corp.example.com`; join SRV-FS01, SRV-WEB01 and CL01. Prompt for credentials with `Get-Credential`; do not store passwords.

### 8.2 Baseline

```powershell
# DC01
.\Initialize-FirewallHuntBaseline.ps1 -Role DC -WhatIf
.\Initialize-FirewallHuntBaseline.ps1 -Role DC
# SRV-FS01
.\Initialize-FirewallHuntBaseline.ps1 -Role FileServer
# SRV-WEB01
.\Initialize-FirewallHuntBaseline.ps1 -Role WebServer
# both servers
gpupdate /force
```

### 8.3 Prove the baseline and checkpoint

```powershell
# CL01
.\Get-FirewallHuntDiagnostics.ps1 -Matrix          # all Tcp = True
```

Checkpoint every VM as `baseline`.

### 8.4 Inject the faults (instructor or partner)

```powershell
# DC01, SRV-FS01, SRV-WEB01 - each applies only its own faults
.\Invoke-FirewallOutageFault.ps1 -Fault All
# SRV-FS01, SRV-WEB01
gpupdate /force
```

Checkpoint as `faulted` so the hunt can be repeated.

### 8.5 Hunt

Work the symptoms in this order — each later fault hides behind an earlier one:

1. **Evidence first.** On a server run `Get-NetFirewallProfile -PolicyStore ActiveStore`. If `LogBlocked` is `False`, find which GPO sets it (`gpresult /h`, then the GPO's Windows Defender Firewall properties) and fix it before anything else.
2. **Profile.** `Get-NetConnectionProfile` on each server. Domain rules (`-Profile Domain`) do nothing on a `Public` network.
3. **Rule scope.** `.\Get-FirewallHuntDiagnostics.ps1 -Port 8080` on SRV-WEB01; compare `RemoteAddress` with the client address.
4. **Block precedence.** `.\Get-FirewallHuntDiagnostics.ps1 -Port 445` on SRV-FS01; look for a `Block` rule and its `Source` GPO.
5. **IPsec.** Look at connection security rules and main-mode SAs on SRV-FS01; a `Require` inbound rule drops clear-text traffic before any allow rule is considered.
6. **Outbound.** On SRV-WEB01 compare `DefaultOutboundAction` in the ActiveStore with what the GPO configures; outbound blocks show as `SEND` in `pfirewall.log`.

Fix each fault at its source (GPO or local store), run `gpupdate /force`, and retest with `-Matrix` after every fix.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Profile | `Get-NetConnectionProfile` (SRV-WEB01) | `NetworkCategory : DomainAuthenticated` |
| Logging | `Get-NetFirewallProfile -PolicyStore ActiveStore` | `LogBlocked True` on all profiles |
| No stray block | `Get-NetFirewallRule -PolicyStore ActiveStore -Action Block -Enabled True` | No rule for TCP 445 |
| No IPsec requirement | `Get-NetIPsecRule -PolicyStore ActiveStore` (SRV-FS01) | No `HUNT Require IPsec SMB` |
| Outbound | `Get-NetFirewallProfile -PolicyStore ActiveStore` (SRV-WEB01) | `DefaultOutboundAction Allow` |
| Application | `.\Get-FirewallHuntDiagnostics.ps1 -Matrix` (CL01) | Every `Tcp` = `True` |
| Share from web tier | `Test-Path \\SRV-FS01\AppData\catalog.txt` (SRV-WEB01) | `True` |

## 10. Expected Output

Client matrix before the fix (illustrative):

```text
Target                       Port Ping  Tcp Address
------                       ---- ----  --- -------
srv-web01.corp.example.com   8080 True False 10.0.100.80
srv-fs01.corp.example.com     445 True False 10.0.100.40
dc01.corp.example.com         445 True  True 10.0.100.10
```

Effective rules for TCP 445 on SRV-FS01 while fault 3 is active (illustrative):

```text
DisplayName                Direction Action Profile RemoteAddress  Source
-----------                --------- ------ ------- -------------  ------
HUNT FILE SMB-In           Inbound   Allow  Domain  LocalSubnet    PersistentStore
HARDEN Block legacy SMB-In Inbound   Block  Any     10.0.100.0/24  corp.example.com\SEC-Hardening-Servers
```

A dropped inbound SMB attempt in `pfirewall.log` once logging is back:

```text
2026-01-12 09:14:03 DROP TCP 10.0.100.50 10.0.100.40 50122 445 52 S 1834521 0 8192 - - - RECEIVE
```

After all fixes, every `Tcp` column reads `True`. Exact event IDs in the Firewall operational log vary by build (2004/2005/2006 on older builds, 2097/2099 on newer ones).

## 11. Troubleshooting Scenarios

| # | Symptom | Evidence | Root cause | Fix |
|---|---|---|---|---|
| 1 | Port 8080 times out; all domain-profile rules ignored on SRV-WEB01 | `Get-NetConnectionProfile` → `Public`; `Get-DnsClientServerAddress` → 192.0.2.53 | NLA cannot locate a DC through the wrong DNS server | `Set-DnsClientServerAddress ... 10.0.100.10`, `Restart-Service NlaSvc -Force` (or disable/enable the NIC) |
| 2 | 8080 still blocked for CL01 after fix 1 | Rule `HUNT WEB App 8080-In` RemoteAddress `10.0.100.128/25`; 5157 for 10.0.100.50 | Scope typo excludes .1–.127 | `Set-NetFirewallRule -DisplayName 'HUNT WEB App 8080-In' -RemoteAddress 10.0.100.0/24` |
| 3 | SMB to SRV-FS01 blocked from everywhere | ActiveStore shows `HARDEN Block legacy SMB-In` from `SEC-Hardening-Servers` | Explicit block overrides every allow rule | Delete the rule from the GPO (or scope it to the networks really meant), `gpupdate /force` |
| 4 | SMB still fails, firewall log shows no DROP for it | `Get-NetIPsecRule -PolicyStore ActiveStore` → `Require` inbound on 445; no main-mode SA with the client | Connection security rule requires IPsec, peers have no rule | Remove the rule, or deploy a matching `Request`/`Require` rule to clients by GPO and verify SAs with `Get-NetIPsecQuickModeSA` |
| 5 | SRV-WEB01 cannot reach DC or file share; `gpupdate` slow | ActiveStore `DefaultOutboundAction Block`; log lines ending in `SEND` | Local outbound default block; GPO leaves outbound "not configured" so the local value wins | `Set-NetFirewallProfile -Profile Domain,Private,Public -DefaultOutboundAction Allow` and set the value explicitly in the GPO |
| 6 | `pfirewall.log` not updated | ActiveStore `LogBlocked False`; `gpresult` shows `FW-Hunt-Baseline` | Logging disabled in the GPO | Re-enable `-LogBlocked True` in the GPO session, `Save-NetGPO` |

## 12. Final Solution

The healthy end state equals the `baseline` checkpoint: `FW-Hunt-Baseline` with logging on, no `SEC-Hardening-Servers` block for SMB (or one scoped so that it excludes the server subnet), SRV-WEB01 on the Domain profile with DNS 10.0.100.10, `HUNT WEB App 8080-In` scoped to 10.0.100.0/24, no IPsec `Require` rule without a peer, and outbound `Allow` on SRV-WEB01 (or outbound default-deny with explicit allow rules as in lab 03-04-02). The `-Matrix` test shows `True` for every path.

## 13. Lessons Learned

- Always look at the **ActiveStore**: it merges GPO and local rules and shows where each one came from.
- One explicit block rule silently defeats every allow rule; review block rules before adding more allows.
- The network profile is part of the rule match. A DNS or NLA problem becomes a firewall outage.
- Connection security rules act before firewall rules; a `Require` rule without a peer looks exactly like a firewall block but leaves no DROP in the classic log.
- Settings a GPO leaves "not configured" fall back to the local store — set defaults explicitly in the GPO.
- Fix logging first: without evidence every other fix is a guess.

## 14. Cleanup and Reset

1. Revert DC01, SRV-FS01, SRV-WEB01 and CL01 to the `baseline` checkpoint (or the pre-lab checkpoint to remove everything).
2. Without checkpoints: on DC01 `Remove-GPO -Name 'SEC-Hardening-Servers'` and `Remove-GPO -Name 'FW-Hunt-Baseline'`; on SRV-FS01 `Remove-NetIPsecRule -DisplayName 'HUNT Require IPsec SMB'`, `Remove-NetFirewallRule -DisplayName 'HUNT FILE SMB-In'`, `Remove-SmbShare -Name AppData -Force`; on SRV-WEB01 `Remove-Website -Name Intranet`, `Remove-NetFirewallRule -DisplayName 'HUNT WEB App 8080-In'`, `Set-NetFirewallProfile -Profile Domain,Private,Public -DefaultOutboundAction NotConfigured`, restore DNS to 10.0.100.10; then `gpupdate /force` on both servers.
3. Disable the WFP audit subcategories if they are not wanted: `auditpol /set /subcategory:"Filtering Platform Packet Drop" /failure:disable` (same for "Filtering Platform Connection").
