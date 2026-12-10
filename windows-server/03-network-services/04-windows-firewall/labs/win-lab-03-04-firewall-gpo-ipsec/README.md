# Lab 03-04 — Firewall Baseline by GPO, IPsec-Secured Application Access and Logging

| Item | Value |
|---|---|
| Lab ID | `win-lab-03-04-firewall-gpo-ipsec` |
| Track / Module | Windows Server — [03-04 Windows Firewall](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — GPO firewall baseline, one IPsec-protected application rule, logging |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2022/2025 evaluation (180-day, free) x2; Windows 11 Enterprise evaluation (90-day, free) x2; any hypervisor — 4 VMs + 1 switch, details in section 3 |
| Exam mapping | Modern: AZ-802 secure Windows Server (firewall, connection security) — confirm on learn.microsoft.com; Legacy: MCSA 70-740/70-741 firewall and IPsec objectives |
| Scope | Modern — Windows Server 2022/2025, Windows 11 |
| Validation status | Static review — scripts not executed |

## 1. Objective

- Deploy a firewall baseline (all profiles on, inbound block, blocked-packet logging, local rules ignored) to application servers by GPO.
- Publish an internal web application on TCP 8443 that only members of `APP-Clients` can reach, and only over IPsec with ESP AES-256.
- Exempt domain controllers from IPsec requirements.
- Verify the effective policy, the IPsec security associations and the firewall log.
- Diagnose two classic faults: profile mismatch and local rules ignored by GPO merge settings.

## 2. Scenario

An internal finance application on SRV-APP01 listens on TCP 8443. Auditors
require that only finance workstations can connect, that traffic is encrypted
even on the LAN, and that administrators cannot quietly open extra ports on the
server. CL01 is a finance workstation; CL02 is a normal workstation that must be
refused.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| DC01 | DC, DNS, GPO management | Windows Server 2022/2025 | 1 |
| SRV-APP01 | Application server (IIS on 8443 simulates the app) | Windows Server 2022/2025 | 1 |
| CL01 | Finance workstation (member of `APP-Clients`) | Windows 11 Enterprise | 1 |
| CL02 | Standard workstation (not a member) | Windows 11 Enterprise | 1 |

All are joined to `corp.example.com`. OUs: `OU=App Servers`, `OU=Workstations` under `DC=corp,DC=example,DC=com`.

**Requirements (lab.yaml `requirements`):**

- Windows Server 2022 or 2025 evaluation (180-day, free from the Microsoft Evaluation Center) or licensed media, 2 VMs
- Windows 11 Enterprise evaluation (90-day, free) or Windows 11 Pro/Enterprise licence, 2 VMs
- Hypervisor: Hyper-V, VMware Workstation, VirtualBox (free) or GNS3/CML with self-built Windows QEMU images

## 4. Topology

```mermaid
flowchart LR
    subgraph LAB["vSwitch LAB-PRIVATE — VLAN 100, 10.0.100.0/24"]
        DC01["DC01<br/>10.0.100.10<br/>IPsec-exempt"]
        APP["SRV-APP01<br/>10.0.100.45<br/>TCP 8443 require IPsec"]
        CL01["CL01<br/>10.0.100.50<br/>APP-Clients"]
        CL02["CL02<br/>10.0.100.51<br/>not authorized"]
    end
    CL01 == "ESP AES-256 / SHA-256<br/>Kerberos computer auth<br/>TCP 8443 allowed" ==> APP
    CL02 -. "SA forms, but computer<br/>not in APP-Clients → blocked" .-> APP
    DC01 -- "GPO: SEC-Firewall-AppServers<br/>SEC-Firewall-Workstations" --- APP
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-APP01 | Ethernet | 10.0.100.45/24 | 10.0.100.1 | 10.0.100.10 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10 |
| CL02 | Ethernet | 10.0.100.51/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

| Hyper-V vSwitch | VLAN | Subnet | VMs |
|---|---|---|---|
| LAB-PRIVATE (Private) | 100 (access, `Set-VMNetworkAdapterVlan -Access -VlanId 100`) | 10.0.100.0/24 | DC01, SRV-APP01, CL01, CL02 |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Initialize-LabAppServer.ps1](scripts/Initialize-LabAppServer.ps1) | SRV-APP01 | IIS with a test page bound to TCP 8443 |
| [scripts/New-LabFirewallGpo.ps1](scripts/New-LabFirewallGpo.ps1) | DC01 | Group, GPOs, profile baseline, firewall and IPsec rules, links |
| [scripts/Test-LabFirewall.ps1](scripts/Test-LabFirewall.ps1) | CL01 / CL02 / SRV-APP01 | Effective policy, SA and connectivity checks, log tail |

## 8. Implementation Steps

**Task 1 — Application.** On SRV-APP01 run `.\Initialize-LabAppServer.ps1 -Port 8443`. Before any GPO, confirm the port is *blocked* from CL01 (`Test-NetConnection srv-app01 -Port 8443` → False) because no rule allows it.

**Task 2 — GPOs.** On DC01:

```powershell
.\New-LabFirewallGpo.ps1 -AppServerOU 'OU=App Servers,DC=corp,DC=example,DC=com' `
    -WorkstationOU 'OU=Workstations,DC=corp,DC=example,DC=com' -AppPort 8443 -WhatIf
.\New-LabFirewallGpo.ps1 -AppServerOU 'OU=App Servers,DC=corp,DC=example,DC=com' `
    -WorkstationOU 'OU=Workstations,DC=corp,DC=example,DC=com' -AppPort 8443
Add-ADGroupMember -Identity APP-Clients -Members 'CL01$'
```

The script builds:

| GPO | Contents |
|---|---|
| `SEC-Firewall-AppServers` | All profiles on, inbound Block, `AllowLocalFirewallRules False`, LogBlocked on Domain profile; predefined groups *Remote Desktop* and *Windows Remote Management* scoped to 10.0.100.0/24; rule *APP 8443 secure only* (`-Authentication Required -Encryption Required -RemoteMachine` = APP-Clients); quick mode set ESP AES-256/SHA-256; connection security rule *Require IPsec APP* (Require inbound / Request outbound, TCP 8443); exemption for DCs |
| `SEC-Firewall-Workstations` | Logging, connection security rule *Request IPsec to APP* (Request/Request to 10.0.100.45 TCP 8443) with the same quick mode set; DC exemption |

**Task 3 — Apply.** Reboot CL01 and CL02 so the new `APP-Clients` membership is in their Kerberos ticket (or `klist -li 0x3e7 purge` then `gpupdate /force`). On SRV-APP01 `gpupdate /force`.

**Task 4 — Test.** Run `.\Test-LabFirewall.ps1 -AppServer srv-app01.corp.example.com -Port 8443` on CL01 and CL02, then on SRV-APP01 with `-ServerSide`.

## 9. Verification

| Check | Where | Command | Expected |
|---|---|---|---|
| Profile | All | `Get-NetConnectionProfile` | DomainAuthenticated |
| Baseline from GPO | SRV-APP01 | `Get-NetFirewallProfile -PolicyStore ActiveStore -Name Domain` | DefaultInboundAction Block, AllowLocalFirewallRules False, LogBlocked True |
| App rule | SRV-APP01 | `Get-NetFirewallRule -PolicyStore ActiveStore -DisplayName 'APP 8443 secure only' \| Get-NetFirewallSecurityFilter` | Authentication Required, Encryption Required, RemoteMachine SDDL |
| SAs | CL01 | `Get-NetIPsecQuickModeSA` | SA to 10.0.100.45, ESP AES256 |
| Access granted | CL01 | `Invoke-WebRequest http://srv-app01:8443 -UseBasicParsing` | StatusCode 200 |
| Access denied | CL02 | `Test-NetConnection srv-app01 -Port 8443` | TcpTestSucceeded False |
| Log | SRV-APP01 | `Get-Content ...\pfirewall.log -Tail 20` | DROP TCP 10.0.100.51 → 10.0.100.45:8443 |

## 10. Expected Output

Representative output.

```text
PS C:\> Get-NetIPsecQuickModeSA      # on CL01

Name               : 6
LocalEndpoint      : 10.0.100.50
RemoteEndpoint     : 10.0.100.45
LocalPort          : 0
RemotePort         : 8443
TransportLayer     : TCP
EncapsulationMode  : Transport
CipherAlgorithm    : AES256
HashAlgorithm      : SHA256
```

```text
PS C:\> Test-NetConnection srv-app01 -Port 8443     # on CL02
WARNING: TCP connect to (10.0.100.45 : 8443) failed
ComputerName     : srv-app01
RemoteAddress    : 10.0.100.45
RemotePort       : 8443
TcpTestSucceeded : False
```

```text
#Fields: date time action protocol src-ip dst-ip src-port dst-port size tcpflags tcpsyn tcpack tcpwin icmptype icmpcode info path pid
2026-11-28 11:02:41 DROP TCP 10.0.100.51 10.0.100.45 50122 8443 0 - 0 0 0 - - - RECEIVE 4
2026-11-28 11:02:44 DROP TCP 10.0.100.51 10.0.100.45 50122 8443 0 - 0 0 0 - - - RECEIVE 4
```

## 11. Troubleshooting Scenarios

**Fault A — Firewall rule profile mismatch**

- *Break it:* in `SEC-Firewall-AppServers` change the app rule to the Private profile: `Set-NetFirewallRule -DisplayName 'APP 8443 secure only' -Profile Private -PolicyStore 'corp.example.com\SEC-Firewall-AppServers'`; `gpupdate /force` on SRV-APP01.
- *Symptoms:* CL01 gets an IPsec SA (`Get-NetIPsecMainModeSA` shows it) but the TCP connection times out; pfirewall.log shows DROP for 10.0.100.50 → 8443.
- *Diagnose:* `Get-NetConnectionProfile` on SRV-APP01 → DomainAuthenticated; `Get-NetFirewallRule -PolicyStore ActiveStore -DisplayName 'APP 8443 secure only' | Select-Object Profile` → Private.
- *Root cause:* the rule applies only to a profile that is not active on the interface.
- *Fix:* set `-Profile Domain`, refresh policy. Variation: the rule is correct but the server's NIC is Public because DNS points at a wrong server — fix DNS and restart NlaSvc.

**Fault B — Local rule ignored because of GPO merge setting**

- *Break it:* on SRV-APP01 an admin adds `New-NetFirewallRule -DisplayName 'Temp monitoring 9100' -Direction Inbound -Protocol TCP -LocalPort 9100 -Action Allow` for a monitoring agent.
- *Symptoms:* the rule is visible in `Get-NetFirewallRule` (PersistentStore) and `wf.msc`, but the monitoring server cannot connect.
- *Diagnose:* `Get-NetFirewallProfile -PolicyStore ActiveStore | Select-Object Name,AllowLocalFirewallRules` → False; `Get-NetFirewallRule -PolicyStore ActiveStore -DisplayName 'Temp monitoring 9100'` returns nothing.
- *Root cause:* the GPO disables local rule merging — by design.
- *Fix:* add the rule to the GPO (change-controlled), not locally.

**Fault C — IPsec required on the server, no rule on the client**

- *Break it:* move CL01 to an OU without `SEC-Firewall-Workstations` and `gpupdate /force`.
- *Symptoms:* CL01 (still in APP-Clients) can no longer connect; no SAs exist.
- *Diagnose:* `Get-NetIPsecRule -PolicyStore ActiveStore` on CL01 is empty; `Get-NetIPsecMainModeSA` empty.
- *Root cause:* server requires inbound authentication; client never initiates IKE/AuthIP.
- *Fix:* return CL01 to the workstation OU (or link the GPO), refresh policy.

**Fault D — Computer group membership not in the Kerberos ticket**

- *Break it:* add CL02 to `APP-Clients` and test immediately without reboot.
- *Symptoms:* still denied for up to 10 hours.
- *Fix:* `klist -li 0x3e7 purge` on CL02 (purges the computer's tickets) or reboot.

## 12. Final Solution

- GPOs built by [New-LabFirewallGpo.ps1](scripts/New-LabFirewallGpo.ps1): `SEC-Firewall-AppServers` linked to `OU=App Servers`, `SEC-Firewall-Workstations` linked to `OU=Workstations`.
- SRV-APP01: IIS on 8443 ([Initialize-LabAppServer.ps1](scripts/Initialize-LabAppServer.ps1)); effective rule *APP 8443 secure only* requiring authenticated, encrypted traffic from `APP-Clients` computers; connection security rule requires inbound IPsec on TCP 8443; DCs exempt.
- CL01 connects with ESP AES-256/SHA-256; CL02 is dropped and logged. [Test-LabFirewall.ps1](scripts/Test-LabFirewall.ps1) reports all checks.

## 13. Lessons Learned

- Check the active **profile** before checking rules; NLA fallback to Public explains many "random" outages.
- Use `-PolicyStore ActiveStore` to see what is really enforced; the local store can be misleading when GPOs disable merging.
- Separate "how traffic is protected" (connection security rules) from "who may connect" (firewall rule with authorized computers/users).
- Roll out IPsec in Request mode, verify SAs, then Require on servers; always exempt DCs/DNS/DHCP.
- Group-based machine authorization depends on the computer's Kerberos ticket — membership changes need a ticket purge or reboot.

> **ملاحظة:** قاعدة "Allow if secure" لا تُنشئ IPsec بنفسها؛ يجب وجود connection security rule على الطرفين حتى يتكوّن الـ SA.

## 14. Cleanup and Reset

1. **Undo deliberate faults** from section 11 (profile, merge setting, client IPsec rule, group membership).
2. **GPOs (DC01).** `Remove-GPO -Name 'SEC-Firewall-AppServers'` and `Remove-GPO -Name 'SEC-Firewall-Workstations'` (removing a GPO also removes its links);
   `Remove-ADGroup -Identity 'APP-Clients'` if no other lab uses it. Then on SRV-APP01, CL01 and CL02 run `gpupdate /force` and check
   `Get-NetFirewallRule -PolicyStore RSOP` is empty of `Corp App`/`Lab Management` rules and `Get-NetIPsecRule -PolicyStore ActiveStore` shows no lab rules.
3. **SRV-APP01.** Remove the 8443 binding (`Remove-WebBinding -Name 'Default Web Site' -Protocol http -Port 8443`) or revert checkpoint `pre-lab-03-04`.
   Delete or archive `%systemroot%\system32\LogFiles\Firewall\pfirewall.log` if you enlarged it.
4. **Checkpoints (fastest).** `Restore-VMCheckpoint -VMName <vm> -Name 'pre-lab-03-04' -Confirm:$false` for SRV-APP01, CL01 and CL02; clean DC01 with step 2.
5. **Emulator project.** GNS3: delete the project in `python3 tools/gns3_launcher.py` or rebuild with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`. CML: stop, wipe and delete the lab.
