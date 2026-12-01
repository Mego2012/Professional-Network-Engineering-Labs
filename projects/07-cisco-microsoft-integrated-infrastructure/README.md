# Project 07 — Cisco and Microsoft Integrated Infrastructure

| Item | Value |
|---|---|
| Project ID | `07-cisco-microsoft-integrated-infrastructure` |
| Difficulty | Advanced |
| Estimated time | 10 hours (Windows build 4 h, Cisco build 3 h, integration tests 3 h) |
| Platforms | GNS3, EVE-NG or CML for Cisco; Hyper-V or VMware Workstation for Windows (bridge the two) |
| Exam mapping | ENCOR 350-401 v1.2 — 4.1, 5.2, 5.4; CCNA 200-301 v1.1 — 4.3, 4.6, 5.7, 5.8; Windows Server (AZ-802) AD DS/DNS/DHCP/NPS objectives — confirm on the official exam page |
| Validation status | Static review — not executed on an emulator |

Most enterprise outages at the boundary between "network" and "server" teams are
integration faults: a relay pointing to the wrong DHCP server, a RADIUS secret
that differs by one character, clocks that drift until Kerberos fails. This
project builds a head office in which Cisco switching and Windows Server 2022
services depend on each other, and then breaks each dependency on purpose.

Related modules: [CCNA 12 IP services](../../ccna/12-ip-services-dhcp-dns-nat-ntp/README.md),
[ENCOR 14 network security](../../ccnp-enterprise/encor/14-network-security/README.md),
[Windows: DHCP and IPAM](../../windows-server/03-network-services/02-dhcp-and-ipam/README.md),
[Windows: NPS, RADIUS and remote access](../../windows-server/03-network-services/03-nps-radius-and-remote-access/README.md),
[Windows: Group Policy](../../windows-server/02-active-directory/03-group-policy/README.md).

## 1. Business Requirements

| ID | Requirement | Design response |
|---|---|---|
| BR-1 | One identity source: staff use their AD account for PCs **and** network-device logins. | NPS (RADIUS) authorises SSH logins by AD group; local `netadmin` only when NPS is unreachable. |
| BR-2 | Only company devices and authenticated users may use wired ports; visitors get Internet only. | 802.1X (PEAP now, EAP-TLS when PKI exists), MAB for printers, guest VLAN 30 on no-response. |
| BR-3 | Addresses for all VLANs come from one managed Windows DHCP server with DNS registration. | `ip helper-address 10.0.100.13` on every client SVI; scopes per VLAN; secure dynamic DNS. |
| BR-4 | All clocks (switches, routers, DCs, clients) agree within 1 s — logs must correlate and Kerberos (5 min skew) must never fail. | Single NTP hierarchy: ISP → HQ-R1 → HQ-CSW1 → access switches; HQ-R1 → DC01 (PDC) → domain members (NT5DS). |
| BR-5 | Device and authentication logs are retained centrally for 90 days. | Syslog from all Cisco devices to SYSLOG01; NPS accounting files + Security log events 6272/6273. |
| BR-6 | Clients are configured centrally, not by hand. | GPOs for Wired AutoConfig, time, DNS suffix, firewall, wired 802.1X profile. |
| BR-7 | Loss of the RADIUS server must not lock users out. | `server dead` → critical authorisation into VLAN 10; device admin falls back to local account. |
| BR-8 | Rogue DHCP servers and ARP spoofing on access ports must be blocked. | DHCP snooping + Dynamic ARP Inspection on HQ-ASW1/2. |

## 2. Architecture

```mermaid
flowchart LR
    subgraph Net["Cisco"]
        R1["HQ-R1<br/>NTP source, NAT"]
        CSW["HQ-CSW1<br/>SVIs + ip helper"]
        ASW["HQ-ASW1/2<br/>802.1X, MAB, snooping, DAI"]
    end
    subgraph MS["Microsoft"]
        DC1["DC01 AD DS/DNS<br/>PDC emulator"]
        DC2["DC02 AD DS/DNS"]
        NET["SRV-NET01<br/>DHCP + NPS"]
    end
    LOG["SYSLOG01<br/>rsyslog"]
    CL["CL01/CL02<br/>Windows 11"]
    CL -- "EAPoL" --> ASW
    ASW -- "RADIUS 1812/1813, CoA 1700" --> NET
    NET -- "LDAP/Kerberos group lookup" --> DC1
    CSW -- "DHCP relay (giaddr)" --> NET
    NET -- "secure dynamic DNS" --> DC1
    R1 -- "NTP" --> CSW
    CSW -- "NTP" --> ASW
    R1 -- "NTP" --> DC1
    DC1 -- "NT5DS" --> DC2
    DC1 -- "GPO, NT5DS" --> CL
    R1 -. syslog .-> LOG
    CSW -. syslog .-> LOG
    ASW -. syslog .-> LOG
```

### Integration matrix

| Cisco feature | Depends on (Microsoft) | Protocol / port | Failure symptom when broken |
|---|---|---|---|
| `ip helper-address` | DHCP scope whose subnet contains giaddr | UDP 67 unicast | Clients get APIPA 169.254.x.x |
| 802.1X / MAB | NPS network policy + AD group membership | RADIUS UDP 1812/1813 | Port stays `Unauthorized`, client lands in guest VLAN |
| VLAN assignment | NPS returns Tunnel-Type 13, Medium 6, Pvt-Group-ID | RADIUS attributes 64/65/81 | Client authenticates but stays in access VLAN |
| Device admin | NPS `Cisco-AV-Pair shell:priv-lvl=15` | RADIUS | Login works but user lands at privilege 1 |
| CoA listener (`aaa server radius dynamic-author`) | Nothing today — NPS does not originate CoA; the listener is pre-staged for a future Cisco ISE | UDP 1700 | n/a |
| NTP | DC01 takes time **from** HQ-R1 | UDP 123 | Kerberos `KRB_AP_ERR_SKEW`, mismatched log times |
| Name resolution in logs | DNS A/PTR records for devices | DNS 53 | Syslog shows IPs only |

### Design decisions

| Decision | Reason |
|---|---|
| DHCP on a member server (SRV-NET01), not on a DC | DHCP on a DC registers DNS records with the DC's computer account; a member server with a dedicated update credential avoids record-ownership and privilege problems. |
| NPS co-located with DHCP | Small site; both are stateless enough to rebuild from scripts. A second NPS is the first extension (section 12). |
| RADIUS for device admin instead of TACACS+ | NPS is already licensed with Windows Server; RADIUS cannot authorise individual commands — acceptable here, project 10 uses TACACS+ for command authorisation. |
| `if-authenticated` in `aaa authorization exec` | When NPS is dead, a locally authenticated admin still gets an exec shell. |
| Critical VLAN = VLAN 10 on `server dead` | Business continuity beats strict enforcement for short NPS outages (documented risk acceptance). |
| HQ-R1 is the single NTP stratum source for both worlds | Prevents the classic split where network devices and the PDC follow different upstreams. |

## 3. Physical Topology

```mermaid
flowchart TB
    NETC(("INTERNET<br/>203.0.113.1"))
    R1["HQ-R1"]
    CSW["HQ-CSW1"]
    A1["HQ-ASW1"]
    A2["HQ-ASW2"]
    DC1["DC01"]
    DC2["DC02"]
    NET["SRV-NET01"]
    LOG["SYSLOG01"]
    C1["CL01"]
    P1["PRN01"]
    C2["CL02"]
    NETC -- "Gi0/0" --- R1
    R1 -- "Gi0/1 — Gi0/1" --- CSW
    CSW -- "Gi0/2 — Gi0/0 trunk" --- A1
    CSW -- "Gi0/3 — Gi0/0 trunk" --- A2
    CSW -- "Gi1/0" --- DC1
    CSW -- "Gi1/1" --- DC2
    CSW -- "Gi1/2" --- NET
    CSW -- "Gi1/3" --- LOG
    A1 -- "Gi0/1" --- C1
    A1 -- "Gi0/2" --- P1
    A2 -- "Gi0/1" --- C2
```

| Device | Image / VM size | Notes |
|---|---|---|
| HQ-R1 | IOSv 15.9(3)M | Gi0/0 to a NAT cloud or an IOSv "ISP" with 203.0.113.1/30 |
| HQ-CSW1, HQ-ASW1/2 | IOSvL2 15.2 | Production: Catalyst 9300 core, 9200 access |
| DC01, DC02 | Windows Server 2022, 2 vCPU, 4 GB | Desktop Experience or Core |
| SRV-NET01 | Windows Server 2022, 2 vCPU, 4 GB | DHCP + NPS |
| SYSLOG01 | Ubuntu Server 24.04, 1 vCPU, 1 GB | rsyslog |
| CL01, CL02 | Windows 11 Enterprise, 2 vCPU, 4 GB | Domain-joined |
| PRN01 | VPCS with fixed MAC `00:50:56:00:40:01` | Simulates a printer |

**Bridging Windows VMs into the emulator:** in GNS3 use a *Cloud* node bound to
the Hyper-V/VMware virtual switch adapter of each VM; in EVE-NG attach a
`pnet` bridge; in CML use an external-connector in bridge mode. Each VM needs its
own bridge so that it lands on the intended switch port.

## 4. Logical Topology

```mermaid
flowchart TB
    subgraph L3["Routed (OSPF area 0)"]
        R1["HQ-R1 Lo0 10.0.0.1"] -- "10.255.0.0/30" --- CSW["HQ-CSW1 Lo0 10.0.0.2"]
    end
    CSW --- V10["VLAN 10 USERS 10.0.10.0/24"]
    CSW --- V20["VLAN 20 VOICE 10.0.20.0/24"]
    CSW --- V30["VLAN 30 GUEST 10.0.30.0/24<br/>ACL-GUEST-IN"]
    CSW --- V40["VLAN 40 PRINTERS 10.0.40.0/24"]
    CSW --- V99["VLAN 99 MGMT 10.0.99.0/24"]
    CSW --- V100["VLAN 100 SERVERS 10.0.100.0/24"]
```

### 802.1X decision flow on a user port (HQ-ASW1 Gi0/1)

```mermaid
sequenceDiagram
    participant C as CL01 (dot3svc)
    participant S as HQ-ASW1 Gi0/1
    participant N as SRV-NET01 (NPS)
    participant D as DC01
    S->>C: EAP-Request/Identity (every 10 s)
    C->>S: EAP-Response/Identity host/CL01.corp.example.com
    S->>N: Access-Request (EAP, NAS-Port-Type Ethernet)
    N->>D: Look up computer account + group GG-Wired-Computers
    N-->>S: Access-Accept + Tunnel-Pvt-Group-ID 10
    S->>C: EAP-Success, port Authorized in VLAN 10
    Note over S: No EAPoL reply after 3 x 10 s: try MAB<br/>MAB reject: guest VLAN 30<br/>NPS dead: critical VLAN 10
```

### NTP hierarchy

| Stratum (approx.) | Device | Source | Authentication |
|---|---|---|---|
| 2–3 | HQ-R1 | ISP 203.0.113.1 (fallback `ntp master 6`) | none to ISP; serves key 1 to clients |
| 3–4 | HQ-CSW1 | HQ-R1 Lo0 10.0.0.1 | MD5 key 1 |
| 4–5 | HQ-ASW1/2 | HQ-CSW1 Lo0 10.0.0.2 | MD5 key 1 |
| 3–4 | DC01 (PDC emulator) | HQ-R1 10.0.0.1 (`w32tm /manualpeerlist:10.0.0.1,0x8 /reliable:yes`) | — |
| — | DC02, members | Domain hierarchy (NT5DS, signed by DC) | Kerberos-signed |
| — | Clients DHCP option 42 | 10.0.0.2 (only used by non-domain devices) | — |

## 5. Addressing Plan

Per [ADDRESSING-STANDARD.md](../../docs/conventions/ADDRESSING-STANDARD.md); site 0 = HQ.

| VLAN | Name | Subnet | Gateway (HQ-CSW1) | DHCP scope (SRV-NET01) | Notes |
|---|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | .50–.250, 8 days | 802.1X default + critical VLAN |
| 20 | VOICE | 10.0.20.0/24 | 10.0.20.1 | .50–.250, option 150 | voice VLAN on user ports |
| 30 | GUEST | 10.0.30.0/24 | 10.0.30.1 | .50–.250, 4 hours | ACL-GUEST-IN: DNS to DCs + Internet only |
| 40 | PRINTERS | 10.0.40.0/24 | 10.0.40.1 | .50–.100, PRN01 reserved .60 | MAB |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | static | switch management, RADIUS source |
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 | static | DCs, NPS, syslog |
| 666 | BLACKHOLE | — | — | — | unused ports, shutdown |
| 999 | NATIVE-UNUSED | — | — | — | trunk native VLAN |

| Device | Interface | IPv4 | Purpose |
|---|---|---|---|
| HQ-R1 | Lo0 | 10.0.0.1/32 | Router ID, NTP, RADIUS, syslog source |
| HQ-R1 | Gi0/0 | 203.0.113.2/30 | Internet (NAT outside), gateway 203.0.113.1 |
| HQ-R1 | Gi0/1 | 10.255.0.1/30 | to HQ-CSW1 |
| HQ-CSW1 | Lo0 | 10.0.0.2/32 | Router ID, NTP source/server |
| HQ-CSW1 | Gi0/1 | 10.255.0.2/30 | to HQ-R1 |
| HQ-CSW1 | Vlan10/20/30/40/99/100 | 10.0.x.1/24 | gateways |
| HQ-ASW1 | Vlan99 | 10.0.99.11/24 | management, gateway 10.0.99.1 |
| HQ-ASW2 | Vlan99 | 10.0.99.12/24 | management, gateway 10.0.99.1 |
| DC01 | Ethernet | 10.0.100.11/24 | AD DS, DNS, PDC |
| DC02 | Ethernet | 10.0.100.12/24 | AD DS, DNS, GC |
| SRV-NET01 | Ethernet | 10.0.100.13/24 | DHCP, NPS |
| SYSLOG01 | ens3 | 10.0.100.20/24 | rsyslog |
| CL01, CL02 | Ethernet | DHCP VLAN 10 | clients |
| PRN01 | eth0 | 10.0.40.60 (reservation) | printer |

DNS: zone `corp.example.com` (AD-integrated, secure updates), reverse zones for
every subnet above, forwarder to the ISP resolver, A records for each Cisco
device created by `Install-ForestRootDC.ps1`.

## 6. Device Configurations

| Device | File | Integration features |
|---|---|---|
| HQ-R1 | [configs/HQ-R1.cfg](configs/HQ-R1.cfg) | NTP stratum source with fallback master, NPS device admin, NAT, OSPF default |
| HQ-CSW1 | [configs/HQ-CSW1.cfg](configs/HQ-CSW1.cfg) | `ip helper-address` on 4 SVIs, guest ACL, authenticated NTP client/server, NPS device admin |
| HQ-ASW1 | [configs/HQ-ASW1.cfg](configs/HQ-ASW1.cfg) | 802.1X multi-domain + MAB, guest/critical VLANs, DHCP snooping, DAI, RADIUS dead detection |
| HQ-ASW2 | [configs/HQ-ASW2.cfg](configs/HQ-ASW2.cfg) | identical policy, management 10.0.99.12 |

### Excerpt — RADIUS and 802.1X on an access switch

```text
aaa authentication dot1x default group NPS
aaa authorization network default group NPS      ! required for VLAN assignment
aaa accounting dot1x default start-stop group NPS
radius server SRV-NET01
 address ipv4 10.0.100.13 auth-port 1812 acct-port 1813
 key CHANGE_ME_LAB_ONLY
 automate-tester username radius-probe probe-on   ! marks server alive/dead proactively
dot1x system-auth-control                          ! global enable - easy to forget
!
interface GigabitEthernet0/1
 authentication host-mode multi-domain             ! one data + one voice device
 authentication order dot1x mab
 authentication event no-response action authorize vlan 30
 authentication event server dead action authorize vlan 10
 authentication port-control auto
 mab
 dot1x pae authenticator
```

On IOS-XE 16.x and later, `authentication convert-to new-style` converts this to
IBNS 2.0 (`policy-map type control subscriber`). Keep the legacy syntax on IOSvL2.

## 7. Server Configurations

| Server | Script | Phases / what it does |
|---|---|---|
| DC01 | [servers/Install-ForestRootDC.ps1](servers/Install-ForestRootDC.ps1) | `Promote`: IP, rename, AD DS forest. `PostConfig`: forwarder, reverse zones, scavenging, device A/PTR records, OUs, NPS-related groups, PDC time from HQ-R1 |
| DC02 | [servers/Install-AdditionalDC.ps1](servers/Install-AdditionalDC.ps1) | `Promote`: additional DC + DNS + GC. `PostConfig`: DNS client order, NT5DS |
| SRV-NET01 | [servers/Install-DhcpServer.ps1](servers/Install-DhcpServer.ps1) | `Prepare`: IP, domain join. `Dhcp`: role, AD authorisation, DNS credential, 4 scopes, options 6/15/42/150, reservation |
| SRV-NET01 | [servers/Install-NpsRadius.ps1](servers/Install-NpsRadius.ps1) | NPAS role, AD registration, 4 RADIUS clients (secret via `Read-Host -AsSecureString`), optional policy import, accounting, audit, certificate check |
| DC01 (GPMC) | [servers/New-ClientBaselineGpo.ps1](servers/New-ClientBaselineGpo.ps1) | `CORP-Client-Network-Baseline` and `CORP-Client-Firewall-Logging` GPOs linked to `OU=Workstations` |

Every script supports `-WhatIf`, `-Confirm` and `-Verbose`; no secret is stored.

### NPS network policies (create in the NPS console, in this order)

| Order | Policy | Conditions | Authentication | Settings returned |
|---|---|---|---|---|
| 1 | NP-01 Device-Admin-Full | Windows Groups = `CORP\GG-Network-Admins`; Client Friendly Name = `HQ-*` | Unencrypted (PAP) — the IOS login sends PAP inside RADIUS; the shared secret protects it | Service-Type = Login; Vendor Specific Cisco-AV-Pair = `shell:priv-lvl=15` |
| 2 | NP-02 Device-Admin-Helpdesk | Windows Groups = `CORP\GG-Network-Helpdesk`; Client Friendly Name = `HQ-*` | PAP | Cisco-AV-Pair = `shell:priv-lvl=1` |
| 3 | NP-03 Wired-8021X | NAS Port Type = Ethernet; Windows Groups = `GG-Wired-Computers` **or** `GG-Wired-Users` | EAP: PEAP (EAP-MSCHAPv2); add "Microsoft: Smart Card or other certificate" for EAP-TLS | Tunnel-Type = VLAN, Tunnel-Medium-Type = 802, Tunnel-Pvt-Group-ID = `10`; Session-Timeout 28800; Termination-Action = RADIUS-Request |
| 4 | NP-04 Printers-MAB | NAS Port Type = Ethernet; Service-Type = Call Check; Windows Groups = `GG-Printers-MAB` | PAP (MAB sends the MAC as user name and password) | Tunnel attributes with Pvt-Group-ID = `40` |

MAB on NPS needs one AD user per MAC address (user name and password = the MAC in
lowercase without separators, e.g. `005056004001`) placed in `GG-Printers-MAB`, and
a fine-grained password policy that exempts that group from complexity. Create
these accounts by hand or from your CMDB; the build scripts deliberately do not
generate passwords. For large MAB estates use Cisco ISE instead.

Wired 802.1X GPO profile (manual, once): *Computer Configuration → Policies →
Windows Settings → Security Settings → Wired Network (IEEE 802.3) Policies →
Create* — "Use Windows Wired Auto Config", "Enable IEEE 802.1X authentication",
method PEAP with "Verify the server's identity" and the NPS certificate's issuing
CA ticked, authentication mode **User or computer authentication**.

### SYSLOG01 (Ubuntu, rsyslog)

`/etc/rsyslog.d/10-network.conf`:

```text
module(load="imudp")
template(name="PerHost" type="string"
         string="/var/log/network/%FROMHOST-IP%/%$YEAR%-%$MONTH%-%$DAY%.log")
ruleset(name="network") {
    action(type="omfile" dynaFile="PerHost" createDirs="on")
    stop
}
input(type="imudp" port="514" ruleset="network")
```

```bash
sudo systemctl restart rsyslog
sudo ufw allow from 10.0.0.0/16 to any port 514 proto udp
# /etc/logrotate.d/network: daily, rotate 90, compress
```

Windows events (NPS 6272/6273, DHCP audit) reach SYSLOG01 through an agent such
as NXLog CE, or stay on Windows via Windows Event Forwarding to DC02 — choose one
and record it in section 12.

## 8. Implementation Procedure

1. **Cisco base** — load HQ-R1 and HQ-CSW1; verify OSPF and that HQ-CSW1 has a
   default route. Load HQ-ASW1/2 **but temporarily** `no dot1x system-auth-control`
   so that the Windows build is not blocked by 802.1X.
2. **DC01** — `Install-ForestRootDC.ps1 -Phase Promote` (twice if renamed), reboot,
   then `-Phase PostConfig`. Check `dcdiag /q` is clean.
3. **DC02** — `Install-AdditionalDC.ps1 -Phase Promote`, reboot, `-Phase PostConfig`.
   Change DC01's DNS client list to `10.0.100.12, 127.0.0.1`.
4. **Time** — on HQ-R1 `show ntp associations` (`*` on 203.0.113.1 or `127.127.1.1`);
   on DC01 `w32tm /query /status` shows Source `10.0.0.1`.
5. **SRV-NET01** — `Install-DhcpServer.ps1 -Phase Prepare` (joins the domain),
   then `-Phase Dhcp`. On HQ-CSW1 ping 10.0.100.13 sourced from each SVI.
6. **DHCP relay test** — connect CL01 with 802.1X still disabled; it must receive a
   10.0.10.x lease. `show ip dhcp snooping binding` on HQ-ASW1 lists it.
7. **NPS** — `Install-NpsRadius.ps1`, then create NP-01…NP-04. Enrol a computer
   certificate on SRV-NET01 (manually or via AD CS).
8. **Device admin** — on HQ-ASW1: `test aaa group NPS <admin-user> <password> new-code`
   must return `User successfully authenticated` with `priv-lvl=15`.
9. **GPOs** — `New-ClientBaselineGpo.ps1`, create the wired 802.1X profile, then
   `gpupdate /force` on CL01/CL02 and confirm `dot3svc` is running.
10. **Enable 802.1X** — `dot1x system-auth-control` on HQ-ASW1/2; bounce Gi0/1;
    `show authentication sessions interface Gi0/1 details` shows `Authorized`,
    method `dot1x`, VLAN 10.
11. **Syslog** — build SYSLOG01; check per-host log files appear.
12. **Testing** — run section 11, then section 9 failure scenarios.

## 9. Failure Scenarios

| ID | Failure | Inject | Expected behaviour | Detection |
|---|---|---|---|---|
| FS-1 | NPS unavailable | Stop `IAS` service on SRV-NET01 | Within 15 s (`dead-criteria time 5 tries 3`) switches mark the server dead; new 802.1X sessions go to critical VLAN 10; admins log in with local `netadmin`. When NPS returns, `automate-tester` marks it alive and `server alive action reinitialize` re-authenticates. | `%RADIUS-4-RADIUS_DEAD`, `show aaa servers` |
| FS-2 | RADIUS shared-secret mismatch | Change the key on HQ-ASW2 only | NPS logs Event 18 "invalid Message-Authenticator"; switch sees no reply → server marked dead → critical VLAN, i.e. the fault *looks like* FS-1 | NPS System log Event ID 18 |
| FS-3 | DHCP relay broken | `no ip helper-address 10.0.100.13` on Vlan10 | New clients get 169.254.x.x; existing leases keep working until T2 | `debug ip dhcp server packet` shows no relay; client `ipconfig /all` |
| FS-4 | Scope missing for a VLAN | Delete scope 10.0.40.0 | Relay works, but SRV-NET01 drops the DISCOVER (no scope for giaddr 10.0.40.1); printers keep old addresses | DHCP log `%windir%\System32\dhcp\DhcpSrvLog-*.log` |
| FS-5 | Clock skew | On DC01 `w32tm /config /manualpeerlist:192.0.2.123,0x8 /update` (unreachable) and set the clock 10 min ahead | DC01 drifts from HQ-R1; Kerberos logons and PEAP machine auth start failing; logs disagree by minutes | `w32tm /stripchart /computer:10.0.0.1`, Event 4771 code 0x25 |
| FS-6 | Rogue DHCP server | Connect a VPCS/router serving DHCP to HQ-ASW1 Gi0/3 | DHCP snooping drops OFFERs on the untrusted port | `%DHCP_SNOOPING-5-DHCP_SNOOPING_UNTRUSTED_PORT` |
| FS-7 | User not in group | Remove a user from `GG-Wired-Users` | NPS rejects (Event 6273 reason 48 "did not match any network policy") → MAB → fail → guest VLAN 30 | `show authentication sessions` VLAN 30 |
| FS-8 | VLAN attribute wrong | Set Tunnel-Pvt-Group-ID = `11` in NP-03 | Switch rejects the authorization (VLAN does not exist), session fails | `%DOT1X-5-FAIL`, `%AUTHMGR-5-VLANASSIGN` |

## 10. Troubleshooting

```mermaid
flowchart TD
    S["Client has no network"] --> A{"show authentication sessions<br/>int Gi0/1 details"}
    A -- "Unauthorized / Running" --> B{"Is NPS alive?<br/>show aaa servers"}
    B -- "DEAD" --> B1["Reachability, key, NPS service, Event 18"]
    B -- "UP" --> C["NPS Security log 6273:<br/>read Reason Code"]
    A -- "Authorized VLAN 30" --> D["No EAPoL from client:<br/>dot3svc, GPO profile"]
    A -- "Authorized VLAN 10" --> E{"ipconfig shows 169.254?"}
    E -- "yes" --> F["ip helper, scope, snooping binding,<br/>DHCP log"]
    E -- "no" --> G["DNS / routing / ACL"]
```

| Area | Cisco command | Windows command / log |
|---|---|---|
| RADIUS reachability | `show aaa servers`, `test aaa group NPS user pass new-code`, `debug radius authentication` | `Get-NpsRadiusClient`, System log Event 13 (unknown client), 18 (bad secret) |
| 802.1X | `show authentication sessions interface Gi0/1 details`, `show dot1x interface Gi0/1 details`, `debug dot1x all` | Security log 6272 (granted), 6273 (denied + reason code), `netsh lan show interfaces` on client |
| DHCP | `show ip dhcp snooping binding`, `show ip interface Vlan10 \| include Helper`, `debug ip dhcp server packet` | `Get-DhcpServerv4ScopeStatistics`, `Get-DhcpServerv4Lease -ScopeId 10.0.10.0`, DhcpSrvLog |
| DAI | `show ip arp inspection statistics vlan 10` | — |
| NTP / time | `show ntp associations detail`, `show ntp status`, `show clock detail` | `w32tm /query /status`, `w32tm /monitor`, `w32tm /query /source` |
| Device admin | `show users`, `debug aaa authorization` | NPS Event 6272 with policy NP-01/NP-02 |
| Syslog | `show logging \| include Logging to` | `tail -f /var/log/network/10.0.99.11/*.log` on SYSLOG01 |

Common NPS reason codes: **16** bad credentials, **48** no matching network policy,
**66** authentication method not enabled in the policy, **265** certificate chain
not trusted by the client, **22** EAP type not supported.

## 11. Testing and Validation

| Test ID | Procedure | Expected result | Actual result |
|---|---|---|---|
| T07-01 | `dcdiag /q` on DC01 and DC02; `repadmin /replsummary` | No errors; 0 replication failures | to be recorded by learner |
| T07-02 | CL01 `ipconfig /all` after boot | Lease from 10.0.10.50–.250, DNS 10.0.100.11/.12, suffix corp.example.com | to be recorded by learner |
| T07-03 | `Resolve-DnsName CL01.corp.example.com` and PTR | A and PTR exist (registered by DHCP/secure update) | to be recorded by learner |
| T07-04 | `show authentication sessions interface Gi0/1 details` on HQ-ASW1 | Method dot1x, status Authorized, VLAN 10, user `host/CL01...` before logon | to be recorded by learner |
| T07-05 | PRN01 connected to HQ-ASW1 Gi0/2 | MAB Authorized, VLAN 40, address 10.0.40.60 | to be recorded by learner |
| T07-06 | Laptop without supplicant on Gi0/3 | After ~30 s lands in VLAN 30, gets 10.0.30.x, can resolve names but cannot ping 10.0.100.13 | to be recorded by learner |
| T07-07 | SSH to HQ-CSW1 as member of GG-Network-Admins; `show privilege` | Privilege level 15 without `enable` | to be recorded by learner |
| T07-08 | SSH as member of GG-Network-Helpdesk | Privilege level 1 | to be recorded by learner |
| T07-09 | FS-1 then restore | Critical VLAN, local login works; automatic recovery | to be recorded by learner |
| T07-10 | `show ntp associations` on HQ-ASW1; `w32tm /stripchart /computer:10.0.0.1 /samples:5` on CL01 | Synchronised; offset < 1 s | to be recorded by learner |
| T07-11 | Shut/no shut Gi0/1 on HQ-ASW1, check SYSLOG01 | `%LINK-3-UPDOWN` from 10.0.99.11 with matching timestamp | to be recorded by learner |
| T07-12 | FS-6 rogue DHCP | Rogue OFFER dropped; clients still get SRV-NET01 leases | to be recorded by learner |
| T07-13 | `gpresult /r /scope computer` on CL01 | Both CORP GPOs applied | to be recorded by learner |

## 12. Final Documentation

### As-built summary

| Component | As built |
|---|---|
| AD forest | `corp.example.com` / `CORP`, functional level Windows Server 2016 (`WinThreshold`), DC01 (all FSMO, PDC time source), DC02 (GC) |
| DNS | AD-integrated forward + 6 reverse zones, secure updates, scavenging 7+7 days, forwarder 203.0.113.1 |
| DHCP | SRV-NET01, 4 scopes, relay from HQ-CSW1 SVIs, DNS update account `svc-dhcp-dns` |
| RADIUS | NPS on SRV-NET01; clients HQ-R1, HQ-CSW1, HQ-ASW1, HQ-ASW2; policies NP-01…NP-04 |
| 802.1X | multi-domain, dot1x→MAB, guest VLAN 30, critical VLAN 10, reauth from server Session-Timeout |
| NTP | ISP → HQ-R1 → HQ-CSW1 → access; HQ-R1 → DC01 → NT5DS |
| Logging | Cisco → SYSLOG01 UDP 514, 90-day rotation; NPS accounting `C:\NPS\Logs` |
| GPOs | `CORP-Client-Network-Baseline`, `CORP-Client-Firewall-Logging`, wired 802.1X profile |

### Change log

| Version | Date | Change |
|---|---|---|
| 1.0 | 2026-12-01 | Initial design, configurations and build scripts (static review) |
| 1.1 | to be recorded by learner | As-built corrections after the lab run |

### Runbook

- **Onboard a network device**: add the RADIUS client (`Install-NpsRadius.ps1 -RadiusClient @{ 'NEW-SW' = '10.0.99.13' }`),
  add the DNS A record, apply the access-switch template, verify T07-07.
- **Rotate the RADIUS secret**: update NPS client first, then each device's `radius server SRV-NET01` key during a
  window; until both sides match the device marks the server dead (FS-2) — do one switch at a time.
- **Add a VLAN**: create the SVI with `ip helper-address`, the DHCP scope (gateway = SVI address), the reverse zone,
  and allow the VLAN on the trunks.
- **Monthly**: review NPS 6273 events by reason code, `Get-DhcpServerv4ScopeStatistics` (> 80 % use → enlarge),
  `w32tm /monitor` across DCs.
- **Extensions**: second NPS (SRV-NET02) as RADIUS server group member, DHCP failover (see project 09), AD CS for
  EAP-TLS (see project 10), migration of 802.1X to IBNS 2.0 on IOS-XE.
