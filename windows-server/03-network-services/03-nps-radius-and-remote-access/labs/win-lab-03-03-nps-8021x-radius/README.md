# Lab 03-03 — NPS as RADIUS for Cisco 802.1X and Device Administration

| Item | Value |
|---|---|
| Lab ID | `win-lab-03-03-nps-8021x-radius` |
| Track / Module | Windows Server — [03-03 NPS, RADIUS and Remote Access](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — first NPS deployment: RADIUS client, 802.1X policies, device administration |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Hyper-V / VMware Workstation for Windows VMs; Cisco switch as physical Catalyst, or Catalyst 9000v / IOSvL2 in EVE-NG or GNS3 bridged to the hypervisor |
| Requirements | Windows Server 2022/2025 evaluation (180-day, free) x2 with AD CS; Windows 11 Enterprise evaluation (90-day, free); Cisco Catalyst 9000v 17.x or physical Catalyst (own licence) — IOSvL2 only for CLI practice; VPCS (free) — details in section 3 |
| Exam mapping | Modern: AZ-802 networking (NPS, remote access) — confirm on learn.microsoft.com; Legacy: MCSA 70-741 "Implement NPS" |
| Scope | Modern — Windows Server 2022/2025, Cisco IOS 15.2 / IOS-XE 17.x |
| Validation status | Static review — scripts and switch config checked by repository linters, not executed |

## 1. Objective

- Install NPS, register it in AD and enable NPS auditing.
- Define the Cisco switch as a RADIUS client with a unique shared secret entered at a secure prompt.
- Build network policies for wired 802.1X (PEAP-MSCHAPv2) with dynamic VLAN assignment, and for switch SSH logins at privilege 15.
- Configure the switch for 802.1X with guest-VLAN fallback, RADIUS dead-server detection and local fallback for management.
- Deploy the client 802.1X profile and verify sessions on both NPS and the switch.

## 2. Scenario

Corp Example's audit found that anyone plugging into a floor port gets full LAN
access and that switch administrators share one local password. Security
requires that (1) staff and domain computers authenticate with their AD
identities and land in VLAN 10, (2) devices without a supplicant get only the
guest VLAN 30, and (3) switch logins use individual AD accounts from the
*NPS-Network-Admins* group, with the local account kept only for emergencies.

## 3. Required Devices

| Device | Role | Image / model | Qty |
|---|---|---|---|
| DC01 | DC, DNS, Enterprise Root CA (`CORP-ROOT-CA`) | Windows Server 2022/2025 | 1 |
| SRV-NPS01 | NPS RADIUS server | Windows Server 2022/2025 | 1 |
| SW1 | Multilayer access switch, 802.1X authenticator, SVIs | Catalyst 9200/3650 (IOS-XE 17.x) or 3560-CX (IOS 15.2); Cat9000v in EVE-NG/CML | 1 |
| CL01 | Domain-joined client with Wired AutoConfig | Windows 11 Enterprise | 1 |
| GUEST01 | Device with no supplicant (802.1X disabled) | Any OS / VPCS | 1 |

Prerequisites: AD CS Enterprise CA installed on DC01 (see
[PKI and certificates](../../../../05-security-and-troubleshooting/03-pki-and-certificates/README.md));
SRV-NPS01 enrolled for a *RAS and IAS Server* template certificate
(Server Authentication EKU, subject `srv-nps01.corp.example.com`).
IOSvL2 implements the 802.1X CLI but its data-plane enforcement is incomplete —
use a physical switch or Cat9000v for reliable results.

**Requirements (lab.yaml `requirements`):**

- Windows Server 2022 or 2025 evaluation (180-day, free from the Microsoft Evaluation Center) or licensed media, 2 VMs (DC01 also runs AD CS)
- Windows 11 Enterprise evaluation (90-day, free) or Windows 11 Pro/Enterprise licence
- Cisco Catalyst 9000v 17.x (own licensed image or CML) or a physical Catalyst 9200/3650/3560-CX; CML-Free substitutes IOL-L2 (802.1X data plane limited)
- VPCS (free, built into GNS3) as the guest device; CML uses an Alpine Linux node
- Hypervisor for the Windows VMs (Hyper-V, VMware Workstation) bridged to EVE-NG, GNS3 or CML

## 4. Topology

```mermaid
flowchart LR
    subgraph SRV["VLAN 100 servers 10.0.100.0/24"]
        DC01["DC01<br/>10.0.100.10<br/>AD, DNS, CA"]
        NPS["SRV-NPS01<br/>10.0.100.30<br/>NPS"]
    end
    SW1["SW1<br/>Vlan100 10.0.100.1<br/>Vlan10 10.0.10.1<br/>Vlan30 10.0.30.1"]
    SRV --- |"Gi1/0/24 access VLAN 100<br/>(to hypervisor external vSwitch)"| SW1
    SW1 --- |"Gi1/0/1 802.1X<br/>auth → VLAN 10"| CL01["CL01<br/>DHCP 10.0.10.x"]
    SW1 --- |"Gi1/0/2 802.1X<br/>no response → VLAN 30"| G["GUEST01<br/>DHCP 10.0.30.x"]
    SW1 -. "RADIUS UDP 1812/1813<br/>source Vlan100" .-> NPS
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| SW1 | Vlan100 | 10.0.100.1/24 | — | Server VLAN gateway, RADIUS source, management |
| SW1 | Vlan10 | 10.0.10.1/24 | — | Staff VLAN gateway, IOS DHCP pool STAFF |
| SW1 | Vlan30 | 10.0.30.1/24 | — | Guest VLAN gateway, IOS DHCP pool GUEST, ACL GUEST-IN |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | DC/DNS/CA |
| SRV-NPS01 | Ethernet | 10.0.100.30/24 | 10.0.100.1 | NPS |
| CL01 | Ethernet | DHCP 10.0.10.50–254 | 10.0.10.1 | Authenticated staff |
| GUEST01 | eth0 | DHCP 10.0.30.50–254 | 10.0.30.1 | Guest fallback |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports | Assignment |
|---|---|---|---|---|---|
| 10 | STAFF | 10.0.10.0/24 | 10.0.10.1 | Gi1/0/1–20 (dynamic) | RADIUS Tunnel-Pvt-Group-ID 10 |
| 30 | GUEST | 10.0.30.0/24 | 10.0.30.1 | Gi1/0/1–20 (fallback) | `authentication event no-response action authorize vlan 30` |
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 | Gi1/0/24 | Static access, to hypervisor external vSwitch `LAB-EXT` (VMs untagged) |
| 666 | BLACKHOLE | — | — | Gi1/0/21–23 | Shut down |
| 999 | AUTH-DEFAULT | — | — | Gi1/0/1–20 static | Unused default VLAN before authentication |

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/final/SW1.cfg](configs/final/SW1.cfg) | SW1 | AAA, RADIUS, 802.1X ports, SVIs, DHCP pools, guest ACL |
| [scripts/Install-NpsLab.ps1](scripts/Install-NpsLab.ps1) | SRV-NPS01 | NPAS role, AD registration, groups, RADIUS client, auditing, firewall, certificate check |
| [scripts/Set-Lab8021xClient.ps1](scripts/Set-Lab8021xClient.ps1) | CL01 | Wired AutoConfig service and PEAP LAN profile (lab alternative to GPO) |
| [scripts/Get-NpsLabAuthEvent.ps1](scripts/Get-NpsLabAuthEvent.ps1) | SRV-NPS01 | Summarise 6272/6273 events with reason codes; optional configuration backup |

## 8. Implementation Steps

**Task 1 — NPS server baseline (SRV-NPS01).**

```powershell
.\Install-NpsLab.ps1 -RadiusClientName SW1 -RadiusClientAddress 10.0.100.1 -WhatIf
.\Install-NpsLab.ps1 -RadiusClientName SW1 -RadiusClientAddress 10.0.100.1
```

You are prompted twice for the shared secret (entered without echo). Use a
random 24+ character value and store it in your password manager; in the switch
configuration it appears only as the placeholder `CHANGE_ME_LAB_ONLY` — replace
it on the device, never in the repository.

**Task 2 — AD objects (DC01).** The script creates the groups `NPS-Wired-Access` and `NPS-Network-Admins` in `OU=Groups`. Add *Domain Computers* and staff users to `NPS-Wired-Access`; add your admin account to `NPS-Network-Admins`. Leave the users' *Network Access Permission* at *Control access through NPS Network Policy*.

**Task 3 — Network policies (NPS console → Policies → Network Policies).** There is no PowerShell cmdlet for network policies, so create them in the console (then back them up with `Export-NpsConfiguration`):

| Order | Policy | Conditions | Constraints | Settings |
|---|---|---|---|---|
| 1 | `SW-Admin-Login` | Windows Groups = CORP\NPS-Network-Admins; Client Friendly Name = SW1; NAS Port Type = Virtual (VPN) | Authentication: *Unencrypted authentication (PAP, SPAP)* only | Standard: Service-Type = Administrative; Vendor Specific: Cisco-AV-Pair = `shell:priv-lvl=15` |
| 2 | `Wired-8021X-Staff` | Windows Groups = CORP\NPS-Wired-Access; NAS Port Type = Ethernet | EAP type: Microsoft PEAP, certificate `srv-nps01.corp.example.com`, inner EAP-MSCHAPv2; uncheck all less-secure methods | Tunnel-Type = Virtual LANs (VLAN); Tunnel-Medium-Type = 802; Tunnel-Pvt-Group-ID = 10 |
| 3 | `Deny-All-Wired` | NAS Port Type = Ethernet | — | Access Permission: Deny |

> PAP between switch and NPS is protected only by the RADIUS shared-secret
> obfuscation. In production, restrict device administration to a management
> VLAN, or use TACACS+ (Cisco ISE) for full command authorization.

Disable the two default policies *Connections to Microsoft Routing and Remote Access server* and *Connections to other access servers* or move them below yours.

**Task 4 — Switch.** Paste [SW1.cfg](configs/final/SW1.cfg), then replace both `CHANGE_ME_LAB_ONLY` values (RADIUS key and local secrets) on the device:

```text
SW1(config)# radius server NPS01
SW1(config-radius-server)# key <secret-entered-on-NPS>
```

Test before touching ports: `test aaa group RADIUS-NPS <admin-user> <password> legacy` (IOS 15) / `new-code` (IOS-XE).

**Task 5 — Client.** Production: GPO *Computer Configuration → Policies → Windows Settings → Security Settings → Wired Network (IEEE 802.3) Policies* with PEAP, server name and `CORP-ROOT-CA` trusted. Lab alternative on CL01:

```powershell
.\Set-Lab8021xClient.ps1 -NpsServerName srv-nps01.corp.example.com -RootCaThumbprint '<CORP-ROOT-CA thumbprint>' -WhatIf
.\Set-Lab8021xClient.ps1 -NpsServerName srv-nps01.corp.example.com -RootCaThumbprint '<CORP-ROOT-CA thumbprint>'
```

**Task 6 — Verify** using Section 9, then run `.\Get-NpsLabAuthEvent.ps1 -Hours 2 -BackupPath C:\NPS\nps-config.xml`.

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| RADIUS reachable | `show aaa servers` | NPS01 state UP, accepts incrementing |
| Staff session | `show authentication sessions interface Gi1/0/1 details` | Method dot1x Authc Success, Vlan Policy 10 |
| Guest fallback | `show authentication sessions interface Gi1/0/2 details` | Status Authorized via guest VLAN 30 |
| Client state | `netsh lan show interfaces` on CL01 | State *Authenticated* |
| NPS decision | `Get-NpsLabAuthEvent.ps1` | 6272 with policy `Wired-8021X-Staff` |
| Device admin | SSH to 10.0.100.1 as AD admin; `show privilege` | Current privilege level is 15 |
| Accounting | `C:\Windows\System32\LogFiles\IN*.log` | Start/stop records from SW1 |

## 10. Expected Output

Representative output.

```text
SW1# show authentication sessions interface GigabitEthernet1/0/1 details
            Interface:  GigabitEthernet1/0/1
          MAC Address:  0015.5d0a.0a32
         IPv4 Address:  10.0.10.51
            User-Name:  host/CL01.corp.example.com
               Status:  Authorized
               Domain:  DATA
       Oper host mode:  single-host
     Oper control dir:  both
      Session timeout:  N/A
    Common Session ID:  0A00640100000012A1B2C3D4
      Acct Session ID:  0x00000009
               Handle:  0x9C000004
       Current Policy:  POLICY_Gi1/0/1

Server Policies:
           Vlan Group:  Vlan: 10

Method status list:
       Method           State
       dot1x            Authc Success
```

```text
SW1# show aaa servers | include RADIUS|State|Access
RADIUS: id 1, priority 1, host 10.0.100.30, auth-port 1812, acct-port 1813
     State: current UP, duration 5412s, previous duration 0s
     Authen: request 14, timeouts 0, failover 0, retransmission 0
             Response: accept 12, reject 2, challenge 48
```

```text
PS C:\> .\Get-NpsLabAuthEvent.ps1 -Hours 2

TimeCreated          EventId Result  User                       Client Policy             Reason
-----------          ------- ------  ----                       ------ ------             ------
28/11/2026 10:41:07  6272    Granted host/CL01.corp.example.com SW1    Wired-8021X-Staff  0
28/11/2026 10:39:55  6273    Denied  CORP\contractor1           SW1    Deny-All-Wired     policy deny
28/11/2026 10:35:12  6272    Granted CORP\netadmin1             SW1    SW-Admin-Login     0
```

## 11. Troubleshooting Scenarios

**Fault A — Shared secret mismatch**

- *Break it:* on SW1 `radius server NPS01` → `key WrongValue123` (any value different from NPS).
- *Symptoms:* every 802.1X attempt fails; CL01 shows *"The authentication failed"*; SW1 `show aaa servers` shows requests and timeouts but no accepts/rejects; ports fall back to VLAN 30 after the EAP timeout.
- *Diagnose:* NPS System log event **18** — *"An Access-Request message was received from RADIUS client 10.0.100.1 with a Message-Authenticator attribute that is not valid"*; no 6272/6273 events at all.
- *Root cause:* NPS silently discards packets whose authenticator does not validate.
- *Fix:* set the same secret on both sides (`Set-NpsRadiusClient -Name SW1 -SharedSecret ...` or re-enter the key on SW1).

**Fault B — Missing `aaa authorization network` (no VLAN assignment)**

- *Break it:* on SW1 `no aaa authorization network default group RADIUS-NPS`.
- *Symptoms:* 6272 (granted) on NPS, port authorized, but CL01 stays in static VLAN 999 and obtains no address (APIPA).
- *Diagnose:* `show authentication sessions int Gi1/0/1 details` — no *Vlan Group* under Server Policies.
- *Root cause:* without network authorization the switch ignores Tunnel-* attributes.
- *Fix:* restore the command and `clear authentication sessions interface Gi1/0/1`.

**Fault C — Network policy order: deny before grant**

- *Break it:* move `Deny-All-Wired` to processing order 1.
- *Symptoms:* all wired users and computers rejected; admins can still SSH (NAS Port Type Virtual does not match the deny).
- *Diagnose:* event 6273 whose *Network Policy Name* field is `Deny-All-Wired` and whose *Reason* text states that the matching policy denies access; `netsh nps show np` lists the processing order.
- *Root cause:* NPS applies the first matching policy and never evaluates `Wired-8021X-Staff`.
- *Fix:* restore order Admin → Staff → Deny.

**Fault D — NPS not registered in AD**

- *Break it:* remove SRV-NPS01$ from *RAS and IAS Servers* and reboot it.
- *Symptoms:* authentication fails for users whose dial-in properties NPS must read; 6273 events report that the account could not be accessed or the user name could not be resolved, and NPS logs a warning at service start that it is not authorized to read account properties in corp.example.com.
- *Fix:* `netsh ras add registeredserver domain=corp.example.com server=SRV-NPS01`, reboot.

## 12. Final Solution

- SW1: [configs/final/SW1.cfg](configs/final/SW1.cfg) — RADIUS group `RADIUS-NPS` (10.0.100.30, source Vlan100, dead criteria), dot1x on Gi1/0/1–20 with VLAN 999 default and guest VLAN 30, VTY login via RADIUS with local fallback, DHCP pools STAFF/GUEST, guest ACL.
- SRV-NPS01: role installed and registered, RADIUS client SW1, auditing enabled, policies `SW-Admin-Login`, `Wired-8021X-Staff`, `Deny-All-Wired` in that order ([Install-NpsLab.ps1](scripts/Install-NpsLab.ps1)); configuration backed up with `Export-NpsConfiguration`.
- CL01: Wired AutoConfig running, PEAP profile validating `srv-nps01.corp.example.com` against `CORP-ROOT-CA` ([Set-Lab8021xClient.ps1](scripts/Set-Lab8021xClient.ps1)).

## 13. Lessons Learned

- When NPS logs nothing, the problem is before policy evaluation: unknown client (event 13), secret mismatch (event 18) or firewall.
- When NPS logs 6273, read the *Network Policy Name* and *Reason Code* — they almost always point straight at the cause.
- First-match policy processing makes order a security control; keep a final explicit deny per NAS Port Type.
- Dynamic VLANs need `aaa authorization network` on the switch, not only attributes on NPS.
- Clients must validate the NPS certificate (server name + trusted root); otherwise PEAP-MSCHAPv2 credentials can be harvested by a rogue authenticator. Plan for EAP-TLS.
- Keep a local emergency account and `local` fallback in the method list so a RADIUS outage does not lock out administrators.

> **ملاحظة:** السمة Tunnel-Pvt-Group-ID وحدها لا تكفي؛ يجب إرسال Tunnel-Type وTunnel-Medium-Type أيضاً، وتفعيل `aaa authorization network` على المحوّل.

## 14. Cleanup and Reset

1. **Undo deliberate faults** from section 11 (shared secret, `aaa authorization network`, policy order, AD registration).
2. **Windows VMs.** Revert checkpoint `pre-lab-03-03` on SRV-NPS01 and CL01 (`Restore-VMCheckpoint -VMName <vm> -Name 'pre-lab-03-03' -Confirm:$false`).
   Without checkpoints: on SRV-NPS01 back up with `Export-NpsConfiguration -Path C:\NPS\before-reset.xml`, delete the three network policies in the
   NPS console, run `Remove-NpsRadiusClient -Name SW1`, and `netsh ras delete registeredserver domain=corp.example.com server=SRV-NPS01`;
   on DC01 delete the groups `NPS-Wired-Access` and `NPS-Network-Admins` if no other lab uses them.
   On CL01 remove the wired profile (`netsh lan delete profilename="<profile>"`) and stop the dot3svc service if it was not running before.
3. **Switch.** `write erase` and `reload` on SW1 (answer *no* to save); on a physical switch also `delete flash:vlan.dat`.
   Remove the RADIUS key from your password manager entry for the lab.
4. **Emulator project.** GNS3: delete the project in `python3 tools/gns3_launcher.py` or rebuild with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`. CML/EVE-NG: stop, wipe and delete the lab.

> Lab 03-03-03 starts from this lab's final state; keep it if you continue immediately.
