# Lab 01-02 — Separate Web Console Host, Secondary Administration Server and Virtual Administration Server

**Scope:** Modern — KSC 15.1 for Windows with the KSC Web Console 15.x on a separate Windows Server host. Menu paths are given for the Web Console; the MMC console offers the same objects under *Administration Server → Administration Servers*. Confirm names for your build on <https://support.kaspersky.com/KSC/15.1/en-US/>.

| Item | Value |
|---|---|
| Lab ID | `ksc-lab-01-02-web-console-hierarchy-virtual-servers` |
| Track / Module | Kaspersky — [01 Architecture and Deployment](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — multi-server design: console tier, hierarchy and delegation |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation |
| Requirements | KSC 15.1 + Web Console with a learner-obtained Kaspersky trial licence; SQL Server Express (free); Windows Server and Windows 11 evaluations (free); Cisco IOSv — details in section 3 |
| Exam mapping | Kaspersky official KSC administration training — architecture, hierarchy and installation (no public exam code) |
| Validation status | Static review — scripts and configs reviewed, not executed on a hypervisor |

## 1. Objective

- Install the KSC Web Console on a dedicated host (WEB01) and make it trust the KSC01 Administration Server certificate on TCP 13299.
- Restrict the OpenAPI port 13299 to the Web Console host and the agent port 13000 to the segments that need it, and prove the scope with a flow test.
- Install a branch Administration Server (KSC02) and add it to KSC01 as a **secondary** server through a router ACL that only allows TCP 13000.
- Show that a policy created on the primary is inherited by devices managed by the secondary server.
- Create a **virtual Administration Server** for a delegated team and connect a test device to it.
- Diagnose three faults: an untrusted certificate in the Web Console, a hierarchy blocked by the ACL, and an OpenAPI scope that is too narrow.

## 2. Scenario

After the pilot (Lab 01-01) Corp acquires a branch office (BR1) with its own
server room and slow WAN link. The security architect decides:

- The Web Console must not run on the Administration Server: the web tier is patched by a different team and must be separable.
- BR1 gets its own Administration Server (KSC02) because its devices will grow to several hundred and the branch must keep working when the WAN is down; HQ must still see BR1 status and push baseline policies.
- The R&D lab team wants to manage their own test devices without seeing production groups: a virtual Administration Server is the delegation model to evaluate.
- The network team only opens the flows the architect documents. Everything else between BR1 and HQ is denied and logged on R1.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| R1 | Router for four segments, ACLs | Cisco IOSv 15.9 | 1 / 512 MB | 1 |
| DC01 | DC and DNS (`corp.example.com`) | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| KSC01 | Primary Administration Server (from Lab 01-01) | Windows Server 2022/2025 Desktop Experience | 4 / 8 GB | 1 |
| WEB01 | KSC Web Console | Windows Server 2022/2025 Desktop Experience | 2 / 4 GB | 1 |
| KSC02 | Secondary Administration Server + SQL Server Express | Windows Server 2022/2025 Desktop Experience | 4 / 6 GB | 1 |
| CL01 | HQ client | Windows 11 Enterprise | 2 / 4 GB | 1 |
| BR1-CL01 | Branch client | Windows 11 Enterprise | 2 / 4 GB | 1 |
| LAB-SW, LAB-CL, BR1-SW, BR1-CL | Segment switches | Hyper-V private virtual switch / GNS3 Ethernet switch | — | 4 |

Software and licences (official sources only, where Kaspersky products are available in your country):

- KSC 15.1 full distribution (same build on KSC01 and KSC02 — a secondary server should not be newer than its primary; check the compatibility note in the help) and the KSC Web Console installer of the matching version.
- A Kaspersky **trial licence** obtained by you from Kaspersky. This repository supplies no keys and no activation workarounds.
- Free evaluations: Windows Server 2022/2025 (180 days), Windows 11 Enterprise (90 days), SQL Server Express.

## 4. Topology

```mermaid
flowchart LR
    subgraph HQS["LAB-SW HQ servers 10.0.100.0/24"]
        DC01["DC01 .10<br/>AD DS, DNS"]
        KSC01["KSC01 .20<br/>Primary Administration Server<br/>13000, 13291, 13299"]
        WEB01["WEB01 .25<br/>KSC Web Console :8080"]
    end
    subgraph HQC["LAB-CL HQ clients 10.0.10.0/24"]
        CL01["CL01 .51"]
    end
    subgraph BRS["BR1-SW BR1 servers 10.1.100.0/24"]
        KSC02["KSC02 .20<br/>Secondary Administration Server"]
    end
    subgraph BRC["BR1-CL BR1 clients 10.1.10.0/24"]
        BRCL["BR1-CL01 .51"]
    end
    R1["R1 IOSv<br/>Gi0/0 10.0.100.1 | Gi0/1 10.0.10.1<br/>Gi0/2 10.1.100.1 ACL KSC-HIERARCHY in<br/>Gi0/3 10.1.10.1 ACL BR1-CLIENTS-IN in"]
    HQS ---|"Gi0/0"| R1
    HQC ---|"Gi0/1"| R1
    BRS ---|"Gi0/2"| R1
    BRC ---|"Gi0/3"| R1
    WEB01 -. "TCP 13299 OpenAPI" .-> KSC01
    KSC02 -. "TCP 13000 secondary to primary" .-> KSC01
    BRCL -. "TCP 13000 agent" .-> KSC02
    CL01 -. "HTTPS 8080" .-> WEB01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.100.1/24 | — | — | HQ servers |
| R1 | GigabitEthernet0/1 | 10.0.10.1/24 | — | — | HQ clients |
| R1 | GigabitEthernet0/2 | 10.1.100.1/24 | — | — | BR1 servers, ACL `KSC-HIERARCHY` in |
| R1 | GigabitEthernet0/3 | 10.1.10.1/24 | — | — | BR1 clients, ACL `BR1-CLIENTS-IN` in |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | DC, DNS |
| KSC01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Primary Administration Server |
| WEB01 | Ethernet | 10.0.100.25/24 | 10.0.100.1 | 10.0.100.10 | Web Console |
| KSC02 | Ethernet | 10.1.100.20/24 | 10.1.100.1 | 10.0.100.10 | Secondary Administration Server |
| CL01 | Ethernet | 10.0.10.51/24 | 10.0.10.1 | 10.0.100.10 | HQ client |
| BR1-CL01 | Ethernet | 10.1.10.51/24 | 10.1.10.1 | 10.0.100.10 | Branch client |

## 6. VLAN Table

Not applicable — each segment is a separate untagged virtual switch routed by R1. In a physical design the BR1 segments would be VLAN 100 and VLAN 10 of site 1 (`10.1.100.0/24`, `10.1.10.0/24`) per the [addressing standard](../../../../docs/conventions/ADDRESSING-STANDARD.md).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing for four segments; ACL `KSC-HIERARCHY` (only TCP 13000 and domain services from KSC02 to HQ) and `BR1-CLIENTS-IN` (branch agents cannot reach KSC01) |
| [scripts/Export-KscServerCertificate.ps1](scripts/Export-KscServerCertificate.ps1) | KSC01 | Copies the public `klserver.cer` for the Web Console installer and prints its thumbprint |
| [scripts/Set-KscOpenApiFirewallScope.ps1](scripts/Set-KscOpenApiFirewallScope.ps1) | KSC01 | Scopes TCP 13299 to WEB01 and TCP 13000 to the agent segments; lists unscoped setup rules (`-WhatIf`) |
| [scripts/Test-KscHierarchyConnectivity.ps1](scripts/Test-KscHierarchyConnectivity.ps1) | WEB01, KSC02, CL01, BR1-CL01 | Expected-vs-actual flow test (PASS/FAIL), including flows that must be blocked |

## 8. Implementation Steps

### Task 1 — Network, names and accounts

1. Load [R1.cfg](configs/final/R1.cfg) on R1. Build WEB01 (10.0.100.25), KSC02 (10.1.100.20) and BR1-CL01 (10.1.10.51) with the addresses in section 5 and join them to `corp.example.com` (`Add-Computer -DomainName corp.example.com -Credential (Get-Credential CORP\Administrator) -Restart`).
2. On DC01 create a DNS alias for the console tier so it can move later, and a group for the delegated team:

```powershell
Add-DnsServerResourceRecordCName -ZoneName corp.example.com -Name kscweb -HostNameAlias WEB01.corp.example.com
New-ADGroup -Name 'GG-KSC-RnD-Admins' -GroupScope Global -GroupCategory Security -Path 'OU=Service Accounts,DC=corp,DC=example,DC=com'
```

3. From KSC02 confirm the ACL allows what the hierarchy needs and nothing else:

```powershell
Test-NetConnection KSC01.corp.example.com -Port 13000   # True
Test-NetConnection KSC01.corp.example.com -Port 13291   # False (denied and logged on R1)
```

On R1: `show access-lists KSC-HIERARCHY` — the deny line counter increases.

### Task 2 — Certificate and Web Console on WEB01

1. On KSC01 export the public certificate to WEB01 and note the thumbprint:

```powershell
.\Export-KscServerCertificate.ps1 -Destination '\\WEB01.corp.example.com\c$\KscCert' -WhatIf
.\Export-KscServerCertificate.ps1 -Destination '\\WEB01.corp.example.com\c$\KscCert'
```

2. On WEB01 run the KSC Web Console installer:
   - Web Console address `kscweb.corp.example.com`, port **8080**, a certificate for the Web Console site (self-signed for the lab, or one issued by your lab CA with the name `kscweb.corp.example.com`).
   - **Trusted Administration Servers:** add `KSC01.corp.example.com`, port **13299**, certificate `C:\KscCert\klserver.cer`.
3. If the Web Console is still installed on KSC01 from Lab 01-01, uninstall it there after WEB01 works, and remove the KSC01 8080 firewall rule.
4. On KSC01 scope the ports:

```powershell
.\Set-KscOpenApiFirewallScope.ps1 -WhatIf
.\Set-KscOpenApiFirewallScope.ps1
```

Read the list printed at the end. If setup created its own unscoped allow rule for 13299, disable it, otherwise the scoped rule has no effect.

5. From CL01 open `https://kscweb.corp.example.com:8080` and log on with a `GG-KSC-Admins` account.

### Task 3 — Secondary Administration Server KSC02

1. On KSC02 install SQL Server Express (instance `KSCSQL`) and KSC 15.1 (custom installation, server address `KSC02.corp.example.com`, same ports as KSC01). Add your trial licence or the licence distribution described in your licence terms.
2. In the Web Console of KSC01: *Devices → Managed devices*, create the group `Branches/BR1`. In that group open the **Administration Servers** folder (MMC: *Administration Servers* node of the group) and start **Add secondary Administration Server**:
   - Address of the secondary server: `KSC02.corp.example.com`, port 13000.
   - Accept the KSC02 certificate after comparing its thumbprint with the one shown on KSC02 (`.\Export-KscServerCertificate.ps1 -Destination C:\Temp\KscCert`).
   - Provide credentials of an administrator of KSC02 when asked.
3. Wait until KSC02 shows as **connected** under `Branches/BR1`. KSC02 initiates the connection to KSC01 on TCP 13000 (the only HQ port the ACL allows).

### Task 4 — Branch device and policy inheritance through the hierarchy

1. On KSC02 deploy Network Agent and KES to BR1-CL01 (procedure of Lab 02-01, run on KSC02) and move it to *Managed devices* of KSC02.
2. On KSC01, at *Managed devices* (root), edit the KES baseline policy: enable *Inherit settings from parent policy* / *Force inheritance of settings in child policies* where your version offers them, and lock **File Threat Protection = On**.
3. On KSC02 open *Policies & profiles*: the KSC01 policy appears as an inherited (hierarchical) policy and its locked settings cannot be changed locally.
4. On KSC01 open *Monitoring & reporting → Dashboard*: add the widget for Administration Server hierarchy / protection status and check that BR1-CL01 data from KSC02 is visible. For full reports including secondary data, enable *Include data from secondary and virtual Administration Servers* in the report template.

### Task 5 — Virtual Administration Server for the R&D team

1. On KSC01, group `Lab/RnD`, *Administration Servers* folder → **New virtual Administration Server**, name `RND`.
2. Assign `CORP\GG-KSC-RnD-Admins` as the administrator of the virtual server (Security section of the virtual server). Do not give the group any role on the physical server.
3. Connect CL01 temporarily to the virtual server to see delegation from both sides (in production you would use a dedicated test device):

```powershell
$na = Join-Path ${env:ProgramFiles(x86)} 'Kaspersky Lab\NetworkAgent'
& (Join-Path $na 'klmover.exe') -address 'KSC01.corp.example.com/RND'
& (Join-Path $na 'klnagchk.exe')
```

The `<server>/<virtual server name>` address form is the documented way to point an agent at a virtual server; verify it in the help topic about connecting devices to a virtual Administration Server for your version.

4. Log on to the Web Console as a member of `GG-KSC-RnD-Admins`: the session shows only the virtual server `RND` and CL01. Then move CL01 back: `klmover.exe -address KSC01.corp.example.com`.

### Task 6 — Run the flow tests

Run on each role and keep the output as evidence for the firewall change request:

```powershell
.\Test-KscHierarchyConnectivity.ps1 -Role WEB01 | Format-Table -AutoSize      # on WEB01
.\Test-KscHierarchyConnectivity.ps1 -Role KSC02 | Format-Table -AutoSize      # on KSC02
.\Test-KscHierarchyConnectivity.ps1 -Role CL01 | Format-Table -AutoSize       # on CL01
.\Test-KscHierarchyConnectivity.ps1 -Role BR1-CL01 | Format-Table -AutoSize   # on BR1-CL01
```

## 9. Verification

| Command / view (where) | Proves |
|---|---|
| `Test-KscHierarchyConnectivity.ps1 -Role <role>` (each host) | Every documented flow is open, and every flow the design blocks is closed |
| `show access-lists` (R1) | `KSC-HIERARCHY` permits TCP 13000 from 10.1.100.20; deny counters show blocked attempts |
| `Get-NetFirewallRule -Group 'Kaspersky Security Center' \| Get-NetFirewallAddressFilter` (KSC01) | 13299 scoped to WEB01, 13000 scoped to the agent segments |
| Web Console → *Administration Servers* in `Branches/BR1` (KSC01) | KSC02 status *Connected* |
| *Policies & profiles* on KSC02 | The KSC01 baseline policy is inherited; locked settings are read-only |
| Web Console logon as `GG-KSC-RnD-Admins` | Only the virtual server `RND` is visible |
| `klnagchk.exe` (CL01) after Task 5 | Agent server address `KSC01.corp.example.com/RND` and connection OK; after the move back, `KSC01.corp.example.com` |
| `Get-NetTCPConnection -RemotePort 13299 -State Established` (WEB01) | The Web Console service holds a session to KSC01 |

## 10. Expected Output

Representative output; addresses come from this lab, wording varies by build.

```text
PS C:\Lab> .\Test-KscHierarchyConnectivity.ps1 -Role KSC02 | Format-Table -AutoSize
Source Target                 RemoteAddress  Port Expected Actual Result Purpose
------ ------                 -------------  ---- -------- ------ ------ -------
KSC02  KSC01.corp.example.com 10.0.100.20   13000 Open     Open   PASS   Secondary to primary Administration Server (TLS)
KSC02  KSC01.corp.example.com 10.0.100.20   13291 Closed   Closed PASS   Branch must not reach the MMC console port
```

```text
R1#show access-lists KSC-HIERARCHY
Extended IP access list KSC-HIERARCHY
    10 permit tcp host 10.1.100.20 host 10.0.100.20 eq 13000 (2214 matches)
    20 permit udp host 10.1.100.20 host 10.0.100.10 eq domain (96 matches)
    ...
    150 permit ip 10.1.100.0 0.0.0.255 10.1.10.0 0.0.0.255 (512 matches)
    160 deny ip any any log (7 matches)
```

```text
PS C:\Lab> .\Export-KscServerCertificate.ps1 -Destination C:\Temp\KscCert
Subject    : CN=KSC01.corp.example.com
Issuer     : CN=KSC01.corp.example.com
NotBefore  : 12/10/2026 09:14:02
NotAfter   : 12/10/2036 09:14:02
Thumbprint : 3F2A...(40 hex characters)...9C1D
DnsNames   : KSC01.corp.example.com
Copied to C:\Temp\KscCert
```

The subject, validity period and SAN of the self-signed Administration Server
certificate depend on the version and on the address entered at installation.

## 11. Troubleshooting Scenarios

### Fault A — Web Console cannot connect after the Administration Server certificate was reissued

- **Break it:** On WEB01 reinstall or reconfigure the Web Console with an old or wrong `klserver.cer` (for example the KSC02 certificate instead of the KSC01 one).
- **Symptoms:** The Web Console logon page loads on 8080, but logon fails with an error that the Administration Server is unavailable or its certificate is not trusted. `Test-KscHierarchyConnectivity.ps1 -Role WEB01` still shows 13299 **PASS**, so the network is not the cause.
- **Diagnose:** Compare the thumbprint printed by `Export-KscServerCertificate.ps1` on KSC01 with the certificate file referenced in the Web Console's trusted server list; read the Web Console logs under its installation folder (the log location is listed in the help topic for Web Console logs).
- **Root cause:** The Web Console pins the Administration Server certificate it trusts. A different certificate means a TLS trust failure, not a port problem.
- **Fix:** Export the current `klserver.cer` again, reconfigure the trusted server entry (rerun the installer in modify/repair mode) and restart the Web Console services.

### Fault B — Secondary server disconnected by an ACL change

- **Break it:** On R1 replace the first ACL entry with the legacy port: `ip access-list extended KSC-HIERARCHY`, `no 10`, `10 permit tcp host 10.1.100.20 host 10.0.100.20 eq 14000`.
- **Symptoms:** KSC02 status under `Branches/BR1` changes to *not connected* after a while; BR1 data disappears from HQ reports; inherited policy changes no longer reach KSC02. BR1-CL01 is still managed normally by KSC02.
- **Diagnose:** `Test-KscHierarchyConnectivity.ps1 -Role KSC02` → 13000 **FAIL**; `show access-lists KSC-HIERARCHY` → deny counter rising, `show logging` shows `%SEC-6-IPACCESSLOGP` entries for 10.1.100.20 → 10.0.100.20 port 13000.
- **Root cause:** The secondary server connects to the primary on TCP 13000 (TLS). The change opened the non-TLS agent port instead.
- **Fix:** Restore line 10 to `eq 13000`. Never open 14000 between servers: it is the optional non-TLS agent port.

### Fault C — OpenAPI scope too narrow after a console host move

- **Break it:** Run `.\Set-KscOpenApiFirewallScope.ps1 -WebConsoleAddress 10.0.100.26` (a planned new console host that does not exist yet).
- **Symptoms:** Web Console logon fails on WEB01; the MMC console on KSC01 keeps working; `Test-KscHierarchyConnectivity.ps1 -Role WEB01` shows 13299 **FAIL** while ping works.
- **Diagnose:** `Get-NetFirewallRule -DisplayName 'KSC - Web Console and OpenAPI (TCP 13299)' | Get-NetFirewallAddressFilter` on KSC01.
- **Root cause:** Host firewall scope no longer includes WEB01.
- **Fix:** Rerun the script with the default addresses (or both hosts during a migration).

## 12. Final Solution

- R1 ([R1.cfg](configs/final/R1.cfg)) routes four segments; `KSC-HIERARCHY` allows KSC02 → KSC01 TCP 13000 and domain services only; `BR1-CLIENTS-IN` keeps branch agents off KSC01.
- WEB01 runs the KSC Web Console at `https://kscweb.corp.example.com:8080` and trusts the KSC01 certificate on TCP 13299; the Web Console is removed from KSC01.
- KSC01 firewall: 13299 only from WEB01 and the server itself; 13000 from HQ servers, HQ clients and BR1 servers.
- KSC02 is a secondary Administration Server under `Branches/BR1`, managing BR1-CL01, inheriting the locked KES baseline policy from KSC01.
- Virtual server `RND` exists with `GG-KSC-RnD-Admins` as its only administrators; CL01 is back on the physical server.

## 13. Lessons Learned

- A separate console tier is cheap isolation: the only flow it needs to the Administration Server is TCP 13299 (confirmed in the KSC 15.1 port table).
- In a hierarchy the secondary server connects to the primary on TCP 13000. Design WAN ACLs from that direction; open the reverse direction only if you deliberately use the "primary connects to secondary" option for a DMZ.
- Certificates are pinned everywhere (Web Console, secondary servers, agents). Back them up (Module 06) and compare thumbprints when something "suddenly" cannot connect.
- Choose secondary servers for autonomy and scale, distribution points for bandwidth, virtual servers for delegation. They are not interchangeable.
- Check firewall rules created by setup: an unscoped setup rule silently defeats a scoped rule.

## 14. Cleanup and Reset

1. Revert all VMs to the checkpoint taken before the lab (`ksc-lab-01-01-final` for KSC01, DC01, CL01) and delete WEB01, KSC02 and BR1-CL01, or reset the GNS3 project.
2. Without checkpoints: on KSC01 delete the virtual server `RND`, remove KSC02 from `Branches/BR1` (*Delete secondary Administration Server*) and delete the groups `Branches/BR1` and `Lab/RnD`; reinstall the Web Console on KSC01 if you still want it there, and rerun `Set-KscServerFirewallRule.ps1` from Lab 01-01 to restore the original rule scopes.
3. Make sure CL01 points to `KSC01.corp.example.com` again (`klnagchk.exe`).
4. On DC01: `Remove-DnsServerResourceRecord -ZoneName corp.example.com -Name kscweb -RRType CName -Force` and `Remove-ADGroup GG-KSC-RnD-Admins`; remove the computer accounts of WEB01, KSC02 and BR1-CL01 if the VMs were deleted.
5. On R1 reload the Lab 01-01 configuration (`configure replace` or `write erase` and paste the earlier `R1.cfg`).
