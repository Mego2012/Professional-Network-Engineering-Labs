# Project 02 — Medium Enterprise Network (Collapsed Core)

| Item | Value |
|---|---|
| Project ID | `02-medium-enterprise-network` |
| Track | [Enterprise projects](../README.md) |
| Difficulty | Advanced |
| Estimated time | 8 hours (build 5 h, failure drills and documentation 3 h) |
| Platforms | GNS3, EVE-NG, CML |
| Images | IOSv 15.9(3)M (ISP1, HQ-R1); IOSvL2 15.2 (HQ-CSW1/2, HQ-ASW1/2/3); Windows Server 2022 (DC01); Ubuntu Server 24.04 (SRV-MON01); VPCS hosts |
| Host RAM | About 9 GB: 2 x 512 MB IOSv, 5 x 768 MB IOSvL2, 4 GB DC01, 1 GB SRV-MON01, VPCS |
| Validation status | Static review — not executed on an emulator |

A 250-user head office outgrows the "one router" model of
[Project 01](../01-small-business-network/README.md). The network now has a
redundant **collapsed core** (two multilayer switches doing both core and
distribution), first-hop redundancy, a routed edge, Windows-based DHCP through
relay agents, and a proper management plane (syslog, SNMPv3, NTP).

Prerequisites: [CCNA 08 STP and EtherChannel](../../ccna/08-stp-and-etherchannel/README.md),
[CCNA 10 OSPF](../../ccna/10-ospf/README.md),
[ENCOR 07 First-hop redundancy](../../ccnp-enterprise/encor/07-first-hop-redundancy/README.md),
[Windows DHCP](../../windows-server/03-network-services/02-dhcp-and-ipam/README.md).

## 1. Business Requirements

| ID | Requirement | Design answer |
|---|---|---|
| BR-01 | No single switch failure may take users offline for more than a few seconds | Two core switches, every access switch dual-homed, HSRP + Rapid PVST+ |
| BR-02 | Core interconnect must survive a single cable failure and offer 2 Gb/s | LACP Port-channel1 (Gi0/0–0/1) |
| BR-03 | Both cores used at the same time | HSRP/STP load sharing: CSW1 active for 10/30/99/100, CSW2 for 20/40 |
| BR-04 | IP addressing managed by the Windows team | Windows DHCP on DC01, `ip helper-address` on every client SVI |
| BR-05 | Internet with one public address | PAT on HQ-R1 |
| BR-06 | Routing must adapt automatically when an edge link fails | OSPF area 0 between HQ-R1 and both cores, default route originated by HQ-R1 |
| BR-07 | Central visibility: logs, SNMP, accurate time | Syslog + SNMPv3 (authPriv) to SRV-MON01, NTP hierarchy from HQ-R1 |
| BR-08 | Guests isolated, printers on their own segment | VLAN 30 with GUEST-IN ACL on both cores, VLAN 40 PRINTERS |
| BR-09 | Management plane protected | SSH only, VTY ACL, SNMP ACL, OSPF MD5 and HSRP MD5 authentication |

## 2. Architecture

```mermaid
flowchart TB
    ISP(("ISP1"))
    R1["HQ-R1<br/>edge · PAT · OSPF ASBR"]
    subgraph CORE["Collapsed core (L3 + L2 distribution)"]
      C1["HQ-CSW1<br/>root/active 10,30,99,100"]
      C2["HQ-CSW2<br/>root/active 20,40"]
    end
    subgraph ACCESS["Access layer (L2)"]
      A1["HQ-ASW1 floor 1"]
      A2["HQ-ASW2 floor 2"]
      A3["HQ-ASW3 servers"]
    end
    ISP --- R1
    R1 --- C1
    R1 --- C2
    C1 === C2
    C1 --- A1 & A2 & A3
    C2 --- A1 & A2 & A3
```

Key design points:

- **Collapsed core.** With one building and fewer than ~10 access switches, a
  separate core layer adds cost without benefit; the two multilayer switches
  combine core and distribution (see
  [collapsed-core architecture](../../docs/architecture/collapsed-core.md)).
- **Layer 2 / Layer 3 boundary at the core.** VLANs span from each access switch
  to both cores (looped triangle), so Rapid PVST+ blocks one uplink per VLAN.
  The STP root and HSRP active router are deliberately the same switch per VLAN,
  so the forwarding path is never "access → standby core → Po1 → active core".
- **Routed edge.** HQ-R1 has two routed /30 links, one to each core. OSPF gives ECMP
  from HQ-R1 to every user subnet and fast rerouting when one link fails. A transit
  SVI (VLAN 900, 10.255.0.8/30) over Po1 keeps a core-to-core adjacency so a core
  that loses its edge link still reaches the Internet.
- **HSRP object tracking.** Each core tracks its link to HQ-R1 (`track 1`). If CSW1
  loses Gi0/2, its HSRP priority drops 110 → 90 and CSW2 (100) takes over the VLANs
  CSW1 was active for, avoiding an extra hop over Po1.
- **DHCP relay.** Both cores relay (`ip helper-address 10.0.100.10`). DC01 receives two
  copies of each DISCOVER (giaddr .2 and .3), both in the scope, and answers both —
  the client takes the first OFFER. This is normal with HSRP pairs.

## 3. Physical Topology

```mermaid
flowchart TB
    ISP1["ISP1 (IOSv)"]
    R1["HQ-R1 (IOSv)<br/>Lo0 10.0.0.1"]
    C1["HQ-CSW1 (IOSvL2)<br/>Lo0 10.0.0.2"]
    C2["HQ-CSW2 (IOSvL2)<br/>Lo0 10.0.0.3"]
    A1["HQ-ASW1<br/>10.0.99.11"]
    A2["HQ-ASW2<br/>10.0.99.12"]
    A3["HQ-ASW3<br/>10.0.99.13"]
    PC1["PC1"]
    PRN1["PRN1"]
    PC2["PC2"]
    G1["GUEST1"]
    PH1["PHONE1"]
    DC01["DC01 10.0.100.10"]
    MON["SRV-MON01 10.0.100.20"]

    ISP1 -- "Gi0/0 — 203.0.113.0/30 — Gi0/0" --- R1
    R1 -- "Gi0/1 — 10.255.0.0/30 — Gi0/2" --- C1
    R1 -- "Gi0/2 — 10.255.0.4/30 — Gi0/2" --- C2
    C1 == "Po1: Gi0/0+Gi0/1 — LACP trunk — Gi0/0+Gi0/1" === C2
    C1 -- "Gi0/3 — Gi0/0" --- A1
    C2 -- "Gi0/3 — Gi0/1" --- A1
    C1 -- "Gi1/0 — Gi0/0" --- A2
    C2 -- "Gi1/0 — Gi0/1" --- A2
    C1 -- "Gi1/1 — Gi0/0" --- A3
    C2 -- "Gi1/1 — Gi0/1" --- A3
    A1 -- "Gi1/0 VLAN 10/voice 20" --- PC1
    A1 -- "Gi1/1 VLAN 40" --- PRN1
    A2 -- "Gi1/0 VLAN 10/voice 20" --- PC2
    A2 -- "Gi1/1 VLAN 30" --- G1
    A2 -- "Gi1/2 VLAN 20" --- PH1
    A3 -- "Gi1/0 VLAN 100" --- DC01
    A3 -- "Gi1/1 VLAN 100" --- MON
```

Cabling table (identical to [lab.yaml](lab.yaml)):

| # | Side A | Side B | Purpose |
|---|---|---|---|
| 1 | ISP1 Gi0/0 | HQ-R1 Gi0/0 | WAN 203.0.113.0/30 |
| 2 | HQ-R1 Gi0/1 | HQ-CSW1 Gi0/2 | Routed 10.255.0.0/30 |
| 3 | HQ-R1 Gi0/2 | HQ-CSW2 Gi0/2 | Routed 10.255.0.4/30 |
| 4–5 | HQ-CSW1 Gi0/0, Gi0/1 | HQ-CSW2 Gi0/0, Gi0/1 | Po1 LACP trunk (incl. VLAN 900) |
| 6–7 | HQ-CSW1 Gi0/3 / HQ-CSW2 Gi0/3 | HQ-ASW1 Gi0/0 / Gi0/1 | Trunks 10,20,30,40,99 |
| 8–9 | HQ-CSW1 Gi1/0 / HQ-CSW2 Gi1/0 | HQ-ASW2 Gi0/0 / Gi0/1 | Trunks 10,20,30,40,99 |
| 10–11 | HQ-CSW1 Gi1/1 / HQ-CSW2 Gi1/1 | HQ-ASW3 Gi0/0 / Gi0/1 | Trunks 99,100 |
| 12–18 | Access ports | PC1, PRN1, PC2, GUEST1, PHONE1, DC01, SRV-MON01 | See section 5.2 |

## 4. Logical Topology

```mermaid
flowchart LR
    subgraph L3["OSPF area 0 (MD5)"]
      R1["HQ-R1 10.0.0.1<br/>default-information originate"]
      C1["HQ-CSW1 10.0.0.2"]
      C2["HQ-CSW2 10.0.0.3"]
      R1 -- "10.255.0.0/30" --- C1
      R1 -- "10.255.0.4/30" --- C2
      C1 -- "VLAN 900 10.255.0.8/30" --- C2
    end
    subgraph SVI["HSRP v2 gateways (VIP .1, CSW1 .2, CSW2 .3)"]
      V10["VLAN 10 USERS 10.0.10.0/24 — active CSW1"]
      V20["VLAN 20 VOICE 10.0.20.0/24 — active CSW2"]
      V30["VLAN 30 GUEST 10.0.30.0/24 — active CSW1, GUEST-IN"]
      V40["VLAN 40 PRINTERS 10.0.40.0/24 — active CSW2"]
      V99["VLAN 99 MGMT 10.0.99.0/24 — active CSW1"]
      V100["VLAN 100 SERVERS 10.0.100.0/24 — active CSW1"]
    end
    C1 -.-> SVI
    C2 -.-> SVI
```

| VLAN | STP root (primary / secondary) | HSRP active (pri 110) | HSRP standby (pri 100) |
|---|---|---|---|
| 10, 30, 99, 100 | HQ-CSW1 (4096) / HQ-CSW2 (8192) | HQ-CSW1 | HQ-CSW2 |
| 20, 40 | HQ-CSW2 (4096) / HQ-CSW1 (8192) | HQ-CSW2 | HQ-CSW1 |
| 900 | HQ-CSW1 / HQ-CSW2 | — (routed transit) | — |

Access switches use priority 61440 so they can never become root; core
downlinks carry `spanning-tree guard root` as a second safeguard.

## 5. Addressing Plan

Site 0 (HQ) per [ADDRESSING-STANDARD.md](../../docs/conventions/ADDRESSING-STANDARD.md).

### 5.1 VLANs

| VLAN | Name | Subnet | VIP / CSW1 / CSW2 | DHCP scope (DC01) | Notes |
|---|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | .1 / .2 / .3 | .50–.254, DNS 10.0.100.10 | voice VLAN 20 on desk ports |
| 20 | VOICE | 10.0.20.0/24 | .1 / .2 / .3 | .50–.254 | |
| 30 | GUEST | 10.0.30.0/24 | .1 / .2 / .3 | .50–.254, DNS 198.51.100.53, 4 h | GUEST-IN ACL |
| 40 | PRINTERS | 10.0.40.0/24 | .1 / .2 / .3 | .50–.254, 7 days; PRN1 reserved .50 | |
| 99 | MGMT | 10.0.99.0/24 | .1 / .2 / .3 | static | switch SVIs |
| 100 | SERVERS | 10.0.100.0/24 | .1 / .2 / .3 | static | DC01, SRV-MON01 |
| 900 | CORE-TRANSIT | 10.255.0.8/30 | — / .9 / .10 | — | OSPF only, Po1 only |
| 666 | BLACKHOLE | — | — | — | unused ports |
| 999 | NATIVE-UNUSED | — | — | — | native VLAN on all trunks |

### 5.2 Hosts and management addresses

| Device | Interface | IPv4 | Gateway |
|---|---|---|---|
| HQ-ASW1 | Vlan99 | 10.0.99.11/24 | 10.0.99.1 |
| HQ-ASW2 | Vlan99 | 10.0.99.12/24 | 10.0.99.1 |
| HQ-ASW3 | Vlan99 | 10.0.99.13/24 | 10.0.99.1 |
| DC01 | Ethernet (ASW3 Gi1/0) | 10.0.100.10/24 | 10.0.100.1 |
| SRV-MON01 | ens3 (ASW3 Gi1/1) | 10.0.100.20/24 | 10.0.100.1 |
| PRN1 | ASW1 Gi1/1 | 10.0.40.50 (DHCP reservation) | 10.0.40.1 |
| PC1 / PC2 / PHONE1 / GUEST1 | ASW ports | DHCP | VLAN VIP |

### 5.3 Loopbacks and point-to-point links

| Item | Subnet | A | B |
|---|---|---|---|
| HQ-R1 Lo0 | 10.0.0.1/32 | | |
| HQ-CSW1 Lo0 | 10.0.0.2/32 | | |
| HQ-CSW2 Lo0 | 10.0.0.3/32 | | |
| HQ-R1 ↔ HQ-CSW1 | 10.255.0.0/30 | HQ-R1 Gi0/1 .1 | HQ-CSW1 Gi0/2 .2 |
| HQ-R1 ↔ HQ-CSW2 | 10.255.0.4/30 | HQ-R1 Gi0/2 .5 | HQ-CSW2 Gi0/2 .6 |
| HQ-CSW1 ↔ HQ-CSW2 | 10.255.0.8/30 | Vlan900 .9 | Vlan900 .10 |
| ISP hand-off | 203.0.113.0/30 | ISP1 .1 | HQ-R1 .2 |
| ISP1 Lo0 / Lo1 | 198.51.100.1/32, 198.51.100.53/32 | web/NTP | DNS |

## 6. Device Configurations

| Device | File | Highlights |
|---|---|---|
| ISP1 | [ISP1.cfg](configs/ISP1.cfg) | DNS server, NTP master |
| HQ-R1 | [HQ-R1.cfg](configs/HQ-R1.cfg) | OSPF + `default-information originate`, PAT, syslog, SNMPv3 |
| HQ-CSW1 | [HQ-CSW1.cfg](configs/HQ-CSW1.cfg) | SVIs, HSRP v2 + tracking, Po1, VLAN 900, OSPF, GUEST-IN |
| HQ-CSW2 | [HQ-CSW2.cfg](configs/HQ-CSW2.cfg) | Mirror of CSW1 with the opposite roles |
| HQ-ASW1 | [HQ-ASW1.cfg](configs/HQ-ASW1.cfg) | Dual uplinks, port security, storm control |
| HQ-ASW2 | [HQ-ASW2.cfg](configs/HQ-ASW2.cfg) | Users, guest kiosk, phone |
| HQ-ASW3 | [HQ-ASW3.cfg](configs/HQ-ASW3.cfg) | Server access, VLANs 99/100 only |

### 6.1 HSRP with tracking (HQ-CSW1, VLAN 10)

```text
track 1 interface GigabitEthernet0/2 line-protocol
interface Vlan10
 ip address 10.0.10.2 255.255.255.0
 ip helper-address 10.0.100.10
 standby version 2
 standby 10 ip 10.0.10.1
 standby 10 priority 110
 standby 10 preempt delay minimum 30
 standby 10 authentication md5 key-string CHANGE_ME_LAB_ONLY
 standby 10 track 1 decrement 20
```

`preempt delay minimum 30` stops a rebooting core from reclaiming the gateway role
before OSPF and STP have converged on it — without the delay, users black-hole
traffic for several seconds after the switch returns.

### 6.2 LACP EtherChannel

Both cores run `channel-group 1 mode active` on Gi0/0–0/1; physical members and
Port-channel1 carry identical trunk settings. Verify with `show etherchannel summary`
(flags `SU` on Po1, `P` on members).

### 6.3 OSPF

Single area 0, MD5 authentication, `passive-interface default` with only the routed
uplinks and Vlan900 active, reference bandwidth 10 Gb/s, point-to-point network type
on every /30 (no DR election, faster adjacency). HQ-R1 originates the default
route only while its static default exists (no `always`): if Gi0/0 goes down the
static route is removed and the default disappears from the cores.

### 6.4 Management plane

| Service | Configuration | Target |
|---|---|---|
| Syslog | `logging host 10.0.100.20`, `logging trap informational`, source Lo0 (cores, R1) or Vlan99 (access) | SRV-MON01 UDP 514 |
| SNMPv3 | view `NETOPS-VIEW`, group `NETOPS` **priv**, user `snmpmon` SHA/AES-128, ACL `SNMP-MGR` | SRV-MON01 |
| NTP | ISP1 → HQ-R1 → everyone `ntp server 10.0.0.1` | |
| SSH | v2, `VTY-ACCESS` permits 10.0.99.0/24 and 10.0.100.0/24 | |

## 7. Server Configurations

| Server | OS | Services | Build |
|---|---|---|---|
| DC01 | Windows Server 2022 | AD DS `corp.example.com`, DNS (forwarder 198.51.100.53), DHCP (4 scopes) | [servers/Install-DC01.ps1](servers/Install-DC01.ps1) |
| SRV-MON01 | Ubuntu Server 24.04 LTS | rsyslog (514/udp+tcp), chrony, net-snmp tools, snmptrapd | [servers/setup-srv-mon01.sh](servers/setup-srv-mon01.sh) |

DHCP scopes created by the script:

| Scope | Range | Router (003) | DNS (006) | Lease |
|---|---|---|---|---|
| VLAN10-USERS 10.0.10.0/24 | .50–.254 | 10.0.10.1 | 10.0.100.10 | 8 h |
| VLAN20-VOICE 10.0.20.0/24 | .50–.254 | 10.0.20.1 | 10.0.100.10 | 8 h |
| VLAN30-GUEST 10.0.30.0/24 | .50–.254 | 10.0.30.1 | 198.51.100.53 | 4 h |
| VLAN40-PRINTERS 10.0.40.0/24 | .50–.254 (PRN1 = .50) | 10.0.40.1 | 10.0.100.10 | 7 days |

SRV-MON01: rsyslog writes `/var/log/network/<hostname>.log` and accepts only
10.0.0.0/24, 10.0.99.0/24 and 10.255.0.0/24 senders; logrotate keeps 30 days. SNMPv3
polling from the server: `snmpwalk -v3 -l authPriv -u snmpmon -a SHA -x AES 10.0.0.2
ifDescr` (passphrases come from `/root/.snmp/snmp.conf`, created interactively). For
SNMPv3 *traps* net-snmp needs each sender's engine ID: read it with `show snmp
engineID` and add a `createUser -e 0x<id> ...` line to `snmptrapd.conf`.

## 8. Implementation Procedure

1. **Lab build.** Create the nodes in section 3; IOSvL2 nodes need 16 interfaces
   (default), IOSv nodes 4. Cable as in the table.
2. **ISP1 and HQ-R1.** Paste configs. HQ-R1 OSPF will wait for its neighbours.
3. **Cores first.** Paste HQ-CSW1 then HQ-CSW2. Check:
   `show etherchannel summary`, `show ip ospf neighbor` (HQ-R1 + peer core = FULL),
   `show standby brief` (roles per section 4), `show spanning-tree root`.
4. **Access switches.** Paste HQ-ASW1/2/3. Check `show spanning-tree vlan 10` —
   Gi0/0 root port, Gi0/1 alternate (blocking) on every access switch for VLAN 10;
   for VLAN 20 the roles flip.
5. **Default route.** On HQ-CSW1 `show ip route ospf` must list `O*E2 0.0.0.0/0 via 10.255.0.1`.
6. **Windows DC01.** Run `Install-DC01.ps1 -Phase Promote`, then `-Phase PostConfig`.
7. **DHCP through relay.** VPCS `ip dhcp` on PC1, PHONE1, GUEST1, PRN1; on DC01 `Get-DhcpServerv4Lease -ScopeId 10.0.10.0`.
8. **SRV-MON01.** `sudo ./setup-srv-mon01.sh --dry-run`, then for real.
9. **Management plane.** `show logging` (host 10.0.100.20, messages sent counter),
   `show snmp user`, `show ntp associations` on every device.
10. **Failure drills** (section 9), then fill in the test plan (section 11).

## 9. Failure Scenarios

| # | Failure | Expected behaviour | Verification |
|---|---|---|---|
| F1 | HQ-CSW1 powered off | HSRP: CSW2 becomes active for 10/30/99/100 after hold time (10 s default). RSTP: access switches promote the alternate port to root port immediately (link-down event). OSPF on HQ-R1 removes 10.255.0.0/30 path; traffic uses CSW2 | `show standby brief` on CSW2 (Active), continuous ping from PC1 to 198.51.100.1 — expect ~10 s loss; `show ip route` on HQ-R1 |
| F2 | HQ-R1 Gi0/1 ↔ HQ-CSW1 link down | OSPF reconverges on HQ-R1 (single path via CSW2); track 1 lowers CSW1 HSRP priority to 90 → CSW2 active for all VLANs | `show track 1` (Down), `show standby brief`, `%HSRP-5-STATECHANGE` in syslog on SRV-MON01 |
| F3 | One Po1 member (Gi0/0) shut | Po1 stays up on Gi0/1; no STP or OSPF change; only bandwidth halves | `show etherchannel summary` (Gi0/0 `D`), `show spanning-tree` unchanged |
| F4 | Both Po1 members shut | Superior BPDUs from CSW1 now reach CSW2 through the access switches, so CSW2 puts those downlinks into *root-inconsistent* state (root guard) for VLANs 10/30/99/100, and CSW1 does the same for 20/40. Access switches keep forwarding on their root port towards the root core, so users still reach the active gateway. On the non-root core the affected SVIs lose all forwarding ports and go down (autostate), so OSPF withdraws those subnets from that core and HQ-R1 stops sending return traffic to it. VLAN 900 is down; each core keeps its own edge link | `show spanning-tree inconsistentports` on both cores, `show ip interface brief \| i Vlan`, `show ip route 10.0.10.0` on HQ-R1 (single path) |
| F5 | HQ-ASW1 uplink Gi0/0 down | RSTP alternate Gi0/1 becomes root port in < 1 s; traffic for VLAN 10 now crosses CSW2 → Po1 → CSW1 (still active gateway) | `show spanning-tree vlan 10` on ASW1, ping loss ≤ 1 packet |
| F6 | ISP link down | HQ-R1 static default withdrawn → `default-information originate` stops → cores lose 0/0; Internet unreachable, internal traffic fine | `show ip route 0.0.0.0` on CSW1 (absent) |
| F7 | DC01 down | Existing leases continue; new clients get no address (APIPA); AD/DNS unavailable | `show ip dhcp` n/a — on VPCS `ip dhcp` times out; restore DC01 or deploy DHCP failover (project 09) |
| F8 | HQ-CSW1 reboots and returns | With `preempt delay minimum 30` CSW1 waits 30 s before reclaiming; no second outage | `show standby` shows "Preemption delayed" countdown |

## 10. Troubleshooting

| Symptom | Diagnostic | Typical root cause | Fix |
|---|---|---|---|
| Both cores show HSRP Active for a VLAN | `show standby brief`, `show interfaces trunk` | VLAN removed from Po1 allowed list, or authentication string mismatch (`%HSRP-4-BADAUTH`) | Add VLAN to Po1 on both sides; align key-string |
| Po1 not forming, members `s`/`I` | `show etherchannel summary`, `show lacp neighbor` | One side `on`, the other `active`; trunk mismatch between members | Same mode both sides; identical member config |
| Clients on VLAN 20 traverse Po1 needlessly | `show spanning-tree vlan 20 root`, `show standby vlan 20` | STP root and HSRP active on different cores | Align root priority with HSRP priority |
| No DHCP for one VLAN | `show ip interface vlan 40 \| i Helper`, DC01 scope list | Missing helper, scope missing or inactive, GUEST-IN blocking bootps | Add helper / scope |
| OSPF neighbour stuck INIT/EXSTART | `show ip ospf interface brief`, `debug ip ospf adj` | MD5 key mismatch, MTU mismatch, network type mismatch | Fix key; same `ip ospf network` both ends |
| Cores have no default route | `show ip ospf database external` | HQ-R1 static default missing (ISP down) or `default-information originate` absent | Restore WAN or add command |
| Syslog server empty | `show logging` (Trap logging: ... messages lines logged), `tcpdump -ni ens3 udp port 514` | Source interface address not in rsyslog AllowedSender list | Align source-interface and AllowedSender |
| SNMPv3 timeout | `show snmp user`, `show snmp group`, `debug snmp packets` | Wrong security level (authNoPriv vs authPriv), SNMP-MGR ACL | Use `-l authPriv`; permit the manager |

## 11. Testing and Validation

| Test ID | Procedure | Expected result | Actual result |
|---|---|---|---|
| T01 | `show etherchannel summary` on both cores | Po1(SU), Gi0/0(P), Gi0/1(P), protocol LACP | To be recorded by learner |
| T02 | `show spanning-tree root` on HQ-ASW1 | Root for 10,30,99 = CSW1 MAC; 20,40 = CSW2 MAC | To be recorded by learner |
| T03 | `show standby brief` on both cores | Active/standby per section 4 table, VIP .1 | To be recorded by learner |
| T04 | `show ip ospf neighbor` on HQ-R1 | 10.0.0.2 and 10.0.0.3 FULL/ - | To be recorded by learner |
| T05 | `show ip route 10.0.10.0` on HQ-R1 | Two equal-cost OSPF paths (via .2 and .6) | To be recorded by learner |
| T06 | `ip dhcp` on PC1, GUEST1, PHONE1, PRN1 | Leases from DC01 scopes; PRN1 gets 10.0.40.50 | To be recorded by learner |
| T07 | PC1 ping 198.51.100.1 | Success; `show ip nat translations` on HQ-R1 shows entry | To be recorded by learner |
| T08 | GUEST1 ping 10.0.100.10 | Fails; GUEST-IN deny counter on the active core increments | To be recorded by learner |
| T09 | SRV-MON01 `ls /var/log/network/` after `shutdown`/`no shutdown` on an access port | File per device with LINK/LINEPROTO messages | To be recorded by learner |
| T10 | `snmpwalk -v3 -l authPriv -u snmpmon ... 10.0.0.2 sysName` | Returns `HQ-CSW1.corp.example.com` | To be recorded by learner |
| T11 | `show ntp status` on HQ-ASW3 | Synchronised to 10.0.0.1 | To be recorded by learner |
| T12 | F1: power off HQ-CSW1 during continuous ping | ≤ 10 s loss, CSW2 active everywhere | To be recorded by learner |
| T13 | F2, F3, F5, F6, F8 | As described in section 9 | To be recorded by learner |

## 12. Final Documentation

### As-built summary

| Area | As built |
|---|---|
| Topology | Collapsed core: 2 x IOSvL2 core, 3 x access, 1 edge router |
| L2 | Rapid PVST+, Po1 LACP, native 999, black-hole 666, root guard on core downlinks, BPDU guard on edge ports |
| L3 | OSPF area 0 (MD5), HSRP v2 with tracking, ECMP from edge to core |
| Services | Windows DHCP via relay, AD DNS, PAT, NTP hierarchy, syslog, SNMPv3 authPriv |
| Hosts | DC01 10.0.100.10, SRV-MON01 10.0.100.20 |

### Change log

| Version | Change | Reason |
|---|---|---|
| 1.0 | Initial build | Project delivery |
| 1.1 | (Optional) HSRP timers `standby N timers msec 250 msec 750` | Sub-second gateway failover if voice quality requires it (see Project 05) |
| 1.2 | (Optional) DHCP failover partner | Remove DC01 as DHCP single point of failure (Project 09) |

### Operational runbook

- **Planned maintenance on a core:** lower its HSRP priorities to 90 (or shut its
  edge link to trigger tracking), confirm the peer is active for all VLANs, then
  work on the switch. Restore and wait for the 30 s preemption delay.
- **Adding a VLAN:** create on both cores and the relevant access switches, add to
  Po1 and access trunk allowed lists, SVI + HSRP on both cores (keep root/active on
  the same switch), OSPF network statement, DHCP scope + helper.
- **Adding an access switch:** two trunks (one per core), root guard on core side,
  priority 61440, management IP 10.0.99.14+, add A record on DC01.
- **Daily checks:** `/var/log/network/*.log` for `%HSRP`, `%OSPF`, `%PM-4-ERR_DISABLE`,
  `%PORT_SECURITY`; DHCP scope utilisation on DC01.
