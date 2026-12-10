# Lab 03-04-02 — Role-Based Firewall Policy by GPO: Tiered Rules, Management Plane, Outbound Filtering and Logging

| Item | Value |
|---|---|
| Lab ID | `win-lab-03-04-02-role-based-firewall-policy` |
| Track / Module | Windows Server — [03-04 Windows Firewall](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — layered, per-role policy for a server estate |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML (not CML-Free: 7 nodes), Hyper-V/VMware for the Windows VMs bridged to the emulator |
| Requirements | Windows Server 2022/2025 evaluation (180-day, free) x3; Windows 11 Enterprise evaluation (90-day, free) x2; Cisco IOSv 15.9 (CML licence or own image) — details in section 3 |
| Exam mapping | Modern: AZ-802 "Manage Windows Firewall", "Implement OS security by using Group Policies", "Manage event logs" (confirm on learn.microsoft.com); Legacy: MCSA 70-740/70-741 firewall objectives |
| Scope | Modern — Windows Server 2022/2025, Windows 11 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Design a **layered** firewall policy: one baseline GPO for every server plus one GPO per server role, linked to role OUs, and predict the merged result.
- Restrict the management plane (RDP, WinRM, remote event log/MMC) to the MGMT subnet 10.0.99.0/24 only.
- Scope service rules by subnet and by role (SMB only from users and web servers; HTTP/HTTPS from anyone).
- Apply **outbound default-deny** to the web tier with explicit allow rules for DNS, AD and the file server.
- Centralise evidence: dropped-packet logging per profile, *Filtering Platform Connection* audit events (5152/5157), and a summary script.
- Verify with an access matrix from three vantage points (user client, admin jump host, web server).

## 2. Scenario

Corp Example's auditors found that every server accepts RDP and WinRM from every client, that web servers can reach the
Internet and any internal host, and that nobody can tell which connections are blocked. The infrastructure team must:

- allow administration only from the jump host network (MGMT VLAN 99);
- expose SMB on file servers only to users and web servers, HTTP/HTTPS on web servers to everybody;
- stop web servers from initiating connections except to DNS/AD on the DCs and SMB to the file server;
- keep a 16 MB dropped-packet log on every server and audit blocked connections in the Security log.

Domain controllers keep their built-in rules in this lab (a DC firewall policy is a separate, careful project).

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS, GPO management | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| SRV-FS01 | File server role (`OU=File,OU=Servers`) | Windows Server 2022/2025 | 2 / 2 GB | 1 |
| SRV-WEB01 | Web server role (`OU=Web,OU=Servers`), IIS | Windows Server 2022/2025 | 2 / 2 GB | 1 |
| R1 | Router for VLANs 10, 99, 100 | Cisco IOSv 15.9 | 1 / 512 MB | 1 |
| CL01 | User client | Windows 11 Pro/Enterprise | 2 / 4 GB | 1 |
| ADM01 | Admin jump host (RSAT) | Windows 11 Pro/Enterprise | 2 / 4 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch / unmanaged switch | — | 1 |

Prerequisites: domain `corp.example.com`; all Windows machines joined; IIS installed on SRV-WEB01 (`Install-WindowsFeature Web-Server`);
share `\\SRV-FS01\Data` and `\\SRV-FS01\WebContent` exist. Take checkpoints `pre-lab-03-04-02` on all Windows VMs.

**Requirements (lab.yaml `requirements`):**

- Windows Server 2022 or 2025 evaluation (180-day, free from the Microsoft Evaluation Center) or licensed media, 3 VMs
- Windows 11 Enterprise evaluation (90-day, free) or Windows 11 Pro/Enterprise licence, 2 VMs
- Cisco IOSv 15.9 (CML reference platform image or own licensed image; CML-Free substitutes IOL-XE)
- Emulator: GNS3 2.2 (free), EVE-NG Community (free) or CML 2.x — **7 nodes exceed the CML-Free 5-node limit**

## 4. Topology

```mermaid
flowchart LR
    subgraph SRV["LAB-SW — SERVERS 10.0.100.0/24"]
        DC01["DC01<br/>10.0.100.10"]
        FS01["SRV-FS01<br/>10.0.100.40<br/>GPO: Baseline + Role-File"]
        WEB01["SRV-WEB01<br/>10.0.100.80<br/>GPO: Baseline + Role-Web"]
    end
    R1["R1 (IOSv)<br/>Gi0/0 10.0.100.1<br/>Gi0/1 10.0.10.1<br/>Gi0/2 10.0.99.1"]
    CL01["CL01<br/>USERS 10.0.10.50"]
    ADM01["ADM01<br/>MGMT 10.0.99.10"]
    R1 -- "Gi0/0" --- SRV
    R1 -- "Gi0/1" --- CL01
    R1 -- "Gi0/2" --- ADM01
    CL01 -. "SMB 445 / HTTP 80,443" .-> FS01
    ADM01 -. "RDP 3389, WinRM 5985/5986" .-> WEB01
    WEB01 -. "outbound only: DNS/AD to DC01, SMB to FS01" .-> FS01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| R1 | Gi0/0 / Gi0/1 / Gi0/2 | 10.0.100.1 / 10.0.10.1 / 10.0.99.1 (/24) | — | — |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-FS01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| SRV-WEB01 | Ethernet | 10.0.100.80/24 | 10.0.100.1 | 10.0.100.10 |
| CL01 | Ethernet | 10.0.10.50/24 | 10.0.10.1 | 10.0.100.10 |
| ADM01 | Ethernet | 10.0.99.10/24 | 10.0.99.1 | 10.0.100.10 |

Policy matrix (what the GPOs must produce):

| Source → Destination | DC01 | SRV-FS01 | SRV-WEB01 |
|---|---|---|---|
| CL01 (10.0.10.0/24) | AD/DNS (built-in DC rules) | SMB 445 ✔, RDP ✘, WinRM ✘ | HTTP/HTTPS ✔, RDP ✘ |
| ADM01 (10.0.99.0/24) | built-in | RDP ✔, WinRM ✔, SMB ✘ | RDP ✔, WinRM ✔ |
| SRV-WEB01 (outbound) | DNS 53, Kerberos 88, LDAP 389, SMB 445 (GPO/SYSVOL), RPC 135 + dynamic | SMB 445 ✔ | — |
| SRV-WEB01 → anything else | — | — | ✘ (outbound default block) |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Members |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | CL01 (R1 Gi0/1) |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | ADM01 (R1 Gi0/2) |
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 | DC01, SRV-FS01, SRV-WEB01 (LAB-SW, R1 Gi0/0) |

Each VLAN is a routed port on R1 (no trunks) to keep the topology small.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing between VLANs 10, 99, 100 |
| [scripts/New-LabRoleFirewallGpo.ps1](scripts/New-LabRoleFirewallGpo.ps1) | DC01 | OUs, three GPOs, profile settings, rules, outbound filtering, audit policy, links |
| [scripts/Test-LabRoleAccess.ps1](scripts/Test-LabRoleAccess.ps1) | CL01, ADM01, SRV-WEB01 | Access matrix with expected results per vantage point |
| [scripts/Get-LabFirewallLogSummary.ps1](scripts/Get-LabFirewallLogSummary.ps1) | Any server | Summarises `pfirewall.log` drops and 5152/5157 events |

## 8. Implementation Steps

**Task 1 — OU structure.** The script creates `OU=Servers` with child OUs `File` and `Web`, and moves SRV-FS01/SRV-WEB01 there (or move them yourself).
GPO precedence: the baseline is linked to `OU=Servers` and is inherited; role GPOs are linked to the child OUs. Firewall rules from all applied
GPOs are **merged** (union); for settings such as profile defaults, the GPO closer to the object wins.

**Task 2 — Build the GPOs (DC01).**

```powershell
.\New-LabRoleFirewallGpo.ps1 -WhatIf
.\New-LabRoleFirewallGpo.ps1
```

| GPO | Linked to | Content |
|---|---|---|
| `FW-Baseline-Servers` | `OU=Servers` | All profiles on; inbound **Block**, outbound Allow; `AllowLocalFirewallRules False` (local rules ignored); logging of dropped packets, 16 MB, `%systemroot%\system32\LogFiles\Firewall\pfirewall.log`; rules *MGMT RDP*, *MGMT WinRM HTTP/HTTPS*, *MGMT Remote Event Log* (RPC/RPC-EPMap) from 10.0.99.0/24; ICMPv4 echo from 10.0.0.0/8; Advanced Audit *Filtering Platform Connection* = Failure, *Filtering Platform Packet Drop* = Failure |
| `FW-Role-FileServers` | `OU=File,OU=Servers` | *FILE SMB-In* TCP 445 from 10.0.10.0/24 and 10.0.100.80 |
| `FW-Role-WebServers` | `OU=Web,OU=Servers` | *WEB HTTP/HTTPS-In* TCP 80/443 from any; outbound default **Block** (closer GPO wins over the baseline); outbound allows: DNS 53 and AD ports to 10.0.100.10, SMB 445 to 10.0.100.10 and 10.0.100.40 |

The NetSecurity cmdlets cannot set audit policy, so set the two audit subcategories in `FW-Baseline-Servers` yourself:
*Computer Configuration → Policies → Windows Settings → Security Settings → Advanced Audit Policy Configuration → Audit Policies →
Object Access → Audit Filtering Platform Connection / Audit Filtering Platform Packet Drop* = **Failure** (the script reminds you at the end).

**Task 3 — Apply and inspect.** On SRV-FS01 and SRV-WEB01: `gpupdate /force`, then

```powershell
Get-NetFirewallProfile -PolicyStore ActiveStore | Format-Table Name,Enabled,DefaultInboundAction,DefaultOutboundAction,AllowLocalFirewallRules,LogBlocked
Get-NetFirewallRule -PolicyStore RSOP | Sort-Object Group | Format-Table DisplayName,Group,Direction,Action
gpresult /scope computer /h C:\Lab\gpresult.html
```

**Task 4 — Access matrix.**

```powershell
.\Test-LabRoleAccess.ps1 -Role User        # on CL01
.\Test-LabRoleAccess.ps1 -Role Admin       # on ADM01
.\Test-LabRoleAccess.ps1 -Role WebServer   # on SRV-WEB01
```

**Task 5 — Evidence.** On SRV-FS01 after CL01's blocked RDP attempt: `.\Get-LabFirewallLogSummary.ps1 -Minutes 15`.
In production forward 5157 events with Windows Event Forwarding (see [auditing and event logs](../../../../05-security-and-troubleshooting/04-auditing-and-event-logs/README.md))
and keep the text log for packet-level detail.

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| GPO links | `Get-GPInheritance -Target 'OU=Web,OU=Servers,DC=corp,DC=example,DC=com'` | Baseline inherited + role GPO linked |
| Effective profiles | `Get-NetFirewallProfile -PolicyStore ActiveStore` (WEB01) | Inbound Block, outbound **Block**, local rules not allowed, logging on |
| Effective rules | `Get-NetFirewallRule -PolicyStore RSOP` | Only Baseline + matching role rules |
| Scope of a rule | `Get-NetFirewallRule -DisplayName 'MGMT RDP' -PolicyStore RSOP \| Get-NetFirewallAddressFilter` | RemoteAddress 10.0.99.0/24 |
| Matrix | `Test-LabRoleAccess.ps1` on three hosts | Every row `Pass` |
| Audit policy | `auditpol /get /subcategory:"Filtering Platform Connection"` | Failure |
| Evidence | `Get-LabFirewallLogSummary.ps1` | Drops and 5157 events for the blocked attempts |

## 10. Expected Output

Representative output; times and ports will differ.

```text
PS C:\> Get-NetFirewallProfile -PolicyStore ActiveStore | Format-Table Name,DefaultInboundAction,DefaultOutboundAction,AllowLocalFirewallRules,LogBlocked   # SRV-WEB01

Name    DefaultInboundAction DefaultOutboundAction AllowLocalFirewallRules LogBlocked
----    -------------------- --------------------- ----------------------- ----------
Domain  Block                Block                 False                   True
Private Block                Block                 False                   True
Public  Block                Block                 False                   True
```

```text
PS C:\> .\Test-LabRoleAccess.ps1 -Role User        # CL01

Target     Port Expected Actual Result
------     ---- -------- ------ ------
srv-fs01   445  Open     Open   Pass
srv-fs01   3389 Blocked  Blocked Pass
srv-web01  80   Open     Open   Pass
srv-web01  3389 Blocked  Blocked Pass
srv-web01  5985 Blocked  Blocked Pass
```

```text
PS C:\> .\Get-LabFirewallLogSummary.ps1 -Minutes 15     # SRV-FS01

Source       Action Protocol DstPort Count
------       ------ -------- ------- -----
10.0.10.50   DROP   TCP      3389    3
10.0.10.50   DROP   TCP      5985    2

Event 5157 (WFP blocked a connection): 5 in the last 15 minutes
```

## 11. Troubleshooting Scenarios

**Fault A — Web servers lose Group Policy after outbound filtering**

- *Break it:* in `FW-Role-WebServers` delete the outbound rule for SMB 445 to the DC (`Remove-NetFirewallRule -GPOSession $s -DisplayName 'WEB-OUT SMB to DC'` inside an `Open-NetGPO` session, then `Save-NetGPO`).
- *Symptoms:* `gpupdate` on SRV-WEB01 fails to read SYSVOL (*"The processing of Group Policy failed … could not access gpt.ini"*); subsequent policy changes never arrive.
- *Diagnose:* `Get-LabFirewallLogSummary.ps1` on SRV-WEB01 shows outbound DROP to 10.0.100.10:445; `gpresult /r` shows an old *Last time Group Policy was applied*.
- *Root cause:* Group Policy reads `\\corp.example.com\SYSVOL` over SMB — an outbound default-deny must include it, plus Kerberos, LDAP, DNS and RPC to the DCs.
- *Fix:* restore the rule. This is why outbound filtering is applied by role and tested before wide rollout. If the server cannot read the corrected GPO, temporarily unlink `FW-Role-WebServers`: the GPO list comes from LDAP (still allowed), so the server drops the role settings without reading their SYSVOL files, regains outbound access, and you re-link the fixed GPO.

**Fault B — Admin RDP from the jump host is blocked on one role**

- *Break it:* in `FW-Role-FileServers` add *Block RDP-In* (TCP 3389, any remote address).
- *Symptoms:* ADM01 reaches SRV-WEB01 but not SRV-FS01 on 3389, although the baseline allows 10.0.99.0/24.
- *Diagnose:* `Get-NetFirewallRule -PolicyStore RSOP -Action Block` on SRV-FS01; the drop appears in `pfirewall.log` with source 10.0.99.10.
- *Root cause:* rules from all GPOs are merged and an explicit **Block** rule beats any Allow rule (unless the allow rule is an authenticated bypass with `-OverrideBlockRules`).
- *Fix:* remove the block rule; express restrictions by narrowing Allow scopes instead of adding Block rules.

**Fault C — Local exception "works on my machine" but not on the server**

- *Break it:* on SRV-FS01 a support engineer runs `New-NetFirewallRule -DisplayName 'Temp backup agent' -Direction Inbound -LocalPort 10000 -Protocol TCP -Action Allow`.
- *Symptoms:* the command succeeds and `Get-NetFirewallRule -DisplayName 'Temp backup agent'` shows it, yet the backup server cannot connect.
- *Diagnose:* `Get-NetFirewallProfile -PolicyStore ActiveStore` → `AllowLocalFirewallRules False`; the rule exists in `PersistentStore` but not in `ActiveStore`.
- *Root cause:* the baseline disables rule merging, by design — only GPO rules are effective.
- *Fix:* add the exception to the role GPO with a tight scope, and delete the local rule.

**Fault D — No evidence in the log**

- *Break it:* in `FW-Baseline-Servers` set `-LogBlocked False` for the Domain profile.
- *Symptoms:* connections are blocked but `pfirewall.log` stays empty for domain-joined servers.
- *Diagnose:* `Get-NetFirewallProfile -Name Domain -PolicyStore ActiveStore | Select LogBlocked,LogFileName`; `Get-NetConnectionProfile` (which profile is active).
- *Fix:* re-enable logging for **all three** profiles; logging is a per-profile setting, and servers can drop to Public if domain detection fails.

## 12. Final Solution

- **DC01:** [New-LabRoleFirewallGpo.ps1](scripts/New-LabRoleFirewallGpo.ps1) creates and links `FW-Baseline-Servers`, `FW-Role-FileServers` and `FW-Role-WebServers` as described in Task 2.
- **R1:** [configs/final/R1.cfg](configs/final/R1.cfg).
- **Verification:** [Test-LabRoleAccess.ps1](scripts/Test-LabRoleAccess.ps1) passes from CL01, ADM01 and SRV-WEB01; [Get-LabFirewallLogSummary.ps1](scripts/Get-LabFirewallLogSummary.ps1) shows the expected drops.

## 13. Lessons Learned

- Build firewall policy in layers: a baseline everyone gets, then role GPOs. Rules merge; profile settings come from the closest GPO.
- Scope allow rules by subnet (management, users, specific servers) instead of adding block rules — Block always wins.
- Outbound default-deny is valuable on exposed tiers, but domain members need DNS, Kerberos, LDAP, RPC and SMB to DCs.
- Disabling local rule merge stops configuration drift but means every exception must go through the GPO.
- Logs and WFP audit events are the evidence you need later — enable them on all profiles before you need them.

References: Microsoft Learn — [Windows Firewall with Advanced Security design guide](https://learn.microsoft.com/windows/security/operating-system-security/network-security/windows-firewall/),
[NetSecurity module](https://learn.microsoft.com/powershell/module/netsecurity/), [Audit Filtering Platform Connection](https://learn.microsoft.com/windows/security/threat-protection/auditing/audit-filtering-platform-connection).

## 14. Cleanup and Reset

1. **GPOs (DC01):** `'FW-Baseline-Servers','FW-Role-FileServers','FW-Role-WebServers' | ForEach-Object { Remove-GPO -Name $_ }` (links are removed with the GPO).
   Move SRV-FS01/SRV-WEB01 back to their original OU if other labs expect it, then delete the empty OUs (clear *Protect from accidental deletion* first:
   `Set-ADOrganizationalUnit -Identity <dn> -ProtectedFromAccidentalDeletion $false; Remove-ADOrganizationalUnit -Identity <dn> -Recursive`).
2. **Servers:** `gpupdate /force`; confirm `Get-NetFirewallProfile -PolicyStore ActiveStore` is back to defaults (outbound Allow); delete local test rules
   (`Remove-NetFirewallRule -DisplayName 'Temp backup agent'`); reset audit with `auditpol /set /subcategory:"Filtering Platform Connection" /failure:disable`.
3. **Checkpoints:** or revert `pre-lab-03-04-02` on SRV-FS01, SRV-WEB01, CL01 and ADM01.
4. **R1:** `write erase`, `reload`. **Emulator project:** delete in `python3 tools/gns3_launcher.py` or rebuild with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`; CML/EVE-NG: stop, wipe and delete the lab.
