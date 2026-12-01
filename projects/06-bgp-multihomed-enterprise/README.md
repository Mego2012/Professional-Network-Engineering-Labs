# Project 06 — BGP Multihomed Enterprise

| Item | Value |
|---|---|
| Project ID | `06-bgp-multihomed-enterprise` |
| Difficulty | Advanced |
| Estimated time | 8 hours (build 4 h, failure testing 3 h, documentation 1 h) |
| Platforms | GNS3, EVE-NG, CML (IOSv 15.9 + IOSvL2 15.2; Windows Server 2022 VM for the web server) |
| Exam mapping | ENARSI 300-410 v1.1 — 1.5, 1.7–1.10; ENCOR 350-401 v1.2 — 3.2.c, 3.3 |
| Validation status | Static review — not executed on an emulator |

CORP (AS 65001) owns the provider-independent prefix `198.51.100.0/24` and connects
its head office to two Internet providers through two edge routers. The project
builds the complete edge: eBGP to both providers, iBGP between the edges, inbound
and outbound traffic engineering, filters that make transit through CORP
impossible, default-route distribution into OSPF, upstream-blackhole detection
with IP SLA and EEM, and a NAT design that keeps working when return traffic
arrives through the other provider.

Related theory: [ENCOR 05 BGP](../../ccnp-enterprise/encor/05-bgp/README.md),
[ENARSI 03 BGP policy and path selection](../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/README.md),
[ENARSI 04 route-maps and prefix-lists](../../ccnp-enterprise/enarsi/04-route-maps-and-prefix-lists/README.md),
[BGP architecture](../../docs/architecture/bgp-architecture.md).

## 1. Business Requirements

| ID | Requirement | How the design meets it |
|---|---|---|
| BR-1 | Internet access must survive the loss of one provider, one edge router or one provider's upstream. | Two ISPs, two edge routers, iBGP, BFD, IP SLA + EEM blackhole detection. |
| BR-2 | ISP1 is contracted as primary (higher committed rate); ISP2 is a cheaper backup. Both directions must prefer ISP1 while it is healthy. | Outbound: local-preference 200 on ISP1 routes. Inbound: 3× AS-path prepend and action community `64501:80` toward ISP2. |
| BR-3 | CORP must never become a transit path between ISP1 and ISP2 (contractual and security requirement). | Outbound route-maps permit only `198.51.100.0/24` **and** only with an empty AS path (`^$`). |
| BR-4 | Only sane routes may be accepted from providers; a provider leak must not overload the edge. | Bogon/own-prefix prefix-list, `/24` maximum length, `maximum-prefix 1000 90 restart 5`. |
| BR-5 | The public web site `198.51.100.10` must stay reachable through either provider. | Identical static NAT on both edges; PI `/24` advertised by both. |
| BR-6 | Users browse the Internet from private addresses. | PAT to per-router loopback addresses in the PI block; NAT roles chosen so asymmetric return traffic is still translated. |
| BR-7 | Failover for a link or router failure within 5 seconds; upstream blackhole within 60 seconds. | BFD 300 ms × 3 on eBGP; OSPF on point-to-point links; IP SLA every 10 s with 30 s down delay. |
| BR-8 | Edge devices must be manageable only from the management VLAN and send logs centrally. | VTY ACL `10.0.99.0/24`, SSH only, syslog to `10.0.99.10`, NTP from the providers. |

Out of scope: IPv6 (an extension task is suggested in section 12), RPKI origin
validation (the providers would perform it), DDoS scrubbing.

## 2. Architecture

```mermaid
flowchart TB
    subgraph Internet["Simulated Internet"]
        INET["INET AS 64510<br/>192.0.2.0/24"]
        ISP1["ISP1 AS 64500<br/>primary"]
        ISP2["ISP2 AS 64501<br/>backup"]
    end
    subgraph CORP["CORP AS 65001 — PI 198.51.100.0/24"]
        R1["HQ-R1<br/>edge primary"]
        R2["HQ-R2<br/>edge secondary"]
        CSW["HQ-CSW1<br/>collapsed core"]
        LAN["VLAN 10 users / 99 mgmt / 100 servers"]
    end
    INET --- ISP1
    INET --- ISP2
    ISP1 --- ISP2
    ISP1 -- "eBGP LP 200 in / MED 50 out" --- R1
    ISP2 -- "eBGP LP 100 in / prepend x3 + 64501:80 out" --- R2
    R1 -- "iBGP Lo0-Lo0 + OSPF" --- R2
    R1 -- "OSPF E1 default metric 10" --- CSW
    R2 -- "OSPF E1 default metric 50" --- CSW
    CSW --- LAN
```

### Design decisions

| Decision | Alternatives considered | Reason |
|---|---|---|
| Two edge routers, one per provider | One router with two ISPs | Removes the edge router as a single point of failure (BR-1). |
| Full iBGP between edges (loopback peering, `next-hop-self`) | Redistribute BGP into OSPF | Keeps provider routes out of the IGP; iBGP carries the ISP1 default to HQ-R2 so HQ-R2 forwards through HQ-R1 while ISP1 is healthy. |
| OSPF `default-information originate` (conditional, no `always`) | Static defaults on the core | The default is withdrawn automatically when a router has no BGP default of its own; E1 metrics 10/50 make HQ-R1 primary. |
| Local-preference for outbound | Weight | Local-preference is shared with the iBGP peer; weight is local to one router and would let HQ-R2 pick ISP2. |
| AS-path prepend **and** provider action community for inbound | MED only | MED is only compared between paths from the same neighbouring AS — ISP1 and ISP2 are different ASes, so MED cannot steer between them. The community `64501:80` makes ISP2 itself prefer the path through ISP1 (local-pref beats AS-path length inside ISP2). MED 50/100 is still set so the policy is ready if a second ISP1 circuit is added. |
| AS-path `^$` + prefix-list on every eBGP outbound | Prefix-list only | Belt and braces: a mistaken `network`/redistribution would still need an empty AS path, and a learned route can never match `^$`. |
| PI `/24` on both edges, anchored by a `Null0` route | Advertise more-specific `/25`s | `/24` is the smallest prefix widely accepted on the Internet; `/25`s would be filtered. |
| Inter-edge link is `ip nat outside` on both routers | Make it inside | Guarantees that a packet is translated exactly once, on the first router it leaves the inside through, and that return traffic arriving via the other provider is un-translated by the router that owns the PAT address (see section 4). |
| IP SLA beacon pinned with a host route per provider | Probe the ISP next hop | Probing the next hop only proves the access link; the beacon `192.0.2.254` behind the provider proves real transit (blackhole detection, BR-7). |

## 3. Physical Topology

```mermaid
flowchart TB
    INET["INET<br/>Gi0/0 | Gi0/1"]
    ISP1["ISP1"]
    ISP2["ISP2"]
    R1["HQ-R1"]
    R2["HQ-R2"]
    CSW["HQ-CSW1"]
    PC1["PC1"]
    WEB["SRV-WEB01"]
    MGMT["MGMT-WS01"]
    ISP1 -- "Gi0/0 — Gi0/0" --- INET
    ISP2 -- "Gi0/0 — Gi0/1" --- INET
    ISP1 -- "Gi0/2 — Gi0/2" --- ISP2
    ISP1 -- "Gi0/1 — Gi0/0" --- R1
    ISP2 -- "Gi0/1 — Gi0/0" --- R2
    R1 -- "Gi0/2 — Gi0/2" --- R2
    R1 -- "Gi0/1 — Gi0/1" --- CSW
    R2 -- "Gi0/1 — Gi0/2" --- CSW
    CSW -- "Gi1/0" --- PC1
    CSW -- "Gi1/1" --- WEB
    CSW -- "Gi1/2" --- MGMT
```

| Device | Role | Image / model | Interfaces used |
|---|---|---|---|
| INET | Simulated Internet (AS 64510) | IOSv 15.9(3)M | Gi0/0, Gi0/1 |
| ISP1, ISP2 | Providers | IOSv 15.9(3)M | Gi0/0–Gi0/2 |
| HQ-R1, HQ-R2 | Edge routers | IOSv 15.9(3)M (ISR 4331 in production) | Gi0/0–Gi0/2 |
| HQ-CSW1 | Collapsed core | IOSvL2 15.2 (Catalyst 9300 in production) | Gi0/1, Gi0/2, Gi1/0–Gi1/2 |
| SRV-WEB01 | Public web server | Windows Server 2022, 2 vCPU, 4 GB | Ethernet |
| MGMT-WS01 | Management + syslog collector | Windows 11 or Server 2022 | Ethernet |
| PC1 | User | VPCS or Windows 11 | eth0 |

Cabling is also listed in [`lab.yaml`](lab.yaml). In production the two ISP
circuits should enter the building through diverse paths and terminate in
different racks with separate power feeds.

## 4. Logical Topology

```mermaid
flowchart LR
    subgraph AS64510
        T["192.0.2.1 test host<br/>192.0.2.254 SLA beacon"]
    end
    subgraph AS64500
        I1["ISP1 203.0.113.0/25"]
    end
    subgraph AS64501
        I2["ISP2 203.0.113.128/25"]
    end
    subgraph AS65001["AS 65001 — OSPF area 0"]
        R1["HQ-R1 Lo0 10.0.0.1<br/>PAT Lo1 198.51.100.129"]
        R2["HQ-R2 Lo0 10.0.0.2<br/>PAT Lo1 198.51.100.130"]
        C["HQ-CSW1 Lo0 10.0.0.3"]
    end
    T --- I1
    T --- I2
    I1 -- "peer 203.0.113.16/30" --- I2
    I1 -- "eBGP 203.0.113.0/30" --- R1
    I2 -- "eBGP 203.0.113.128/30" --- R2
    R1 -- "iBGP 10.0.0.1-10.0.0.2" --- R2
    R1 --- C
    R2 --- C
```

### Routing policy summary

| Direction | Router | Policy object | Effect |
|---|---|---|---|
| In from ISP1 | HQ-R1 | `RM-ISP1-IN` | `PL-INBOUND-SANE`, local-preference 200 |
| In from ISP2 | HQ-R2 | `RM-ISP2-IN` | `PL-INBOUND-SANE`, local-preference 100 |
| Out to ISP1 | HQ-R1 | `RM-ISP1-OUT` | only `198.51.100.0/24` with AS path `^$`, MED 50 |
| Out to ISP2 | HQ-R2 | `RM-ISP2-OUT` | same match; prepend `65001 65001 65001`, community `64501:80`, MED 100 |
| ISP side | ISP1/ISP2 | `RM-CUSTOMER-CORP-IN` | customer LP 120, or LP 80 when action community `<asn>:80` is present; tag `<asn>:100` |
| ISP side | ISP1/ISP2 | `RM-PEER-OUT` | export only customer-tagged and own routes to peers/transit (valley-free) |

**Resulting inbound path.** ISP2 receives CORP's prefix twice: from CORP with
LP 80 (community) and from ISP1 over peering with LP 100. ISP2 therefore uses the
peering path, and because its own best path is not a customer route it does not
export it to INET. INET sees only `64500 65001`. All inbound traffic enters via
ISP1 until the ISP1 path disappears; then ISP2's customer route becomes best and
is exported (`64501 65001 65001 65001 65001`).

**Default route distribution.** Each edge originates a default into OSPF only
while a non-OSPF default exists in its routing table. HQ-R1 (eBGP default, AD 20)
originates E1 metric 10. HQ-R2's BGP best path is the iBGP default from HQ-R1
(LP 200, AD 200), which loses to HQ-R1's OSPF default (AD 110) in the RIB — so
HQ-R2 normally does **not** originate and `show ip bgp` on HQ-R2 shows the
default as `r` (RIB-failure). This is expected and harmless: forwarding goes to
HQ-R1 either way. When HQ-R1's default disappears, HQ-R2's eBGP default
(AD 20) enters the RIB and HQ-R2 starts originating E1 metric 50.

### NAT design (why the inter-edge link is NAT outside)

| Traffic | First inside→outside crossing | Translated by | Return arrives at | Un-translated by |
|---|---|---|---|---|
| PC1 → Internet, normal | HQ-R1 Gi0/1 → Gi0/0 | HQ-R1 (→ .129) | HQ-R1 via ISP1 | HQ-R1 |
| PC1 → Internet, return via ISP2 | — | HQ-R1 (→ .129) | HQ-R2 Gi0/0, routed over Gi0/2 (outside→outside, no NAT) | HQ-R1 on Gi0/2 (outside) |
| PC1 → R2 → R1 (core prefers R2, e.g. during convergence) | HQ-R2 Gi0/1 → Gi0/2 | HQ-R2 (→ .130) | via R1, routed to Lo1 owner R2 | HQ-R2 |
| Internet → 198.51.100.10 | arrives on either Gi0/0 | static NAT on the receiving router | reply leaves via HQ-R1 | static NAT is stateless 1:1, so either router can translate |

The PAT loopbacks are advertised into OSPF so either edge can route return
traffic to the router that owns the translation.

## 5. Addressing Plan

Follows [ADDRESSING-STANDARD.md](../../docs/conventions/ADDRESSING-STANDARD.md).

### Public and provider addressing

| Prefix | Owner | Use |
|---|---|---|
| `198.51.100.0/24` | CORP AS 65001 (PI) | Advertised to both ISPs |
| `198.51.100.10/32` | CORP | Static NAT for SRV-WEB01 |
| `198.51.100.129/32`, `.130/32` | CORP | PAT addresses on HQ-R1 / HQ-R2 Loopback1 |
| `203.0.113.0/25` | ISP1 | ISP1 aggregate, CORP link, transit, peering |
| `203.0.113.128/25` | ISP2 | ISP2 aggregate, CORP link, transit |
| `192.0.2.0/24` | INET AS 64510 | Test host `.1`, SLA beacon `.254` |

### Interface table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| HQ-R1 | Lo0 | 10.0.0.1/32 | Router ID, iBGP source |
| HQ-R1 | Lo1 | 198.51.100.129/32 | PAT address |
| HQ-R1 | Gi0/0 | 203.0.113.2/30 | to ISP1 Gi0/1 (NAT outside) |
| HQ-R1 | Gi0/1 | 10.255.0.1/30 | to HQ-CSW1 Gi0/1 (NAT inside) |
| HQ-R1 | Gi0/2 | 10.255.0.9/30 | to HQ-R2 Gi0/2 (NAT outside) |
| HQ-R2 | Lo0 | 10.0.0.2/32 | Router ID, iBGP source |
| HQ-R2 | Lo1 | 198.51.100.130/32 | PAT address |
| HQ-R2 | Gi0/0 | 203.0.113.130/30 | to ISP2 Gi0/1 (NAT outside) |
| HQ-R2 | Gi0/1 | 10.255.0.5/30 | to HQ-CSW1 Gi0/2 (NAT inside) |
| HQ-R2 | Gi0/2 | 10.255.0.10/30 | to HQ-R1 Gi0/2 (NAT outside) |
| HQ-CSW1 | Lo0 | 10.0.0.3/32 | Router ID |
| HQ-CSW1 | Gi0/1 | 10.255.0.2/30 | routed to HQ-R1 |
| HQ-CSW1 | Gi0/2 | 10.255.0.6/30 | routed to HQ-R2 |
| HQ-CSW1 | Vlan10 / 99 / 100 | 10.0.10.1, 10.0.99.1, 10.0.100.1 /24 | gateways |
| ISP1 | Gi0/1 / Gi0/0 / Gi0/2 / Lo0 | 203.0.113.1/30, .9/30, .17/30, .33/32 | customer, transit, peer, RID |
| ISP2 | Gi0/1 / Gi0/0 / Gi0/2 / Lo0 | 203.0.113.129/30, .137/30, .18/30, .161/32 | customer, transit, peer, RID |
| INET | Gi0/0 / Gi0/1 | 203.0.113.10/30, 203.0.113.138/30 | to ISP1 / ISP2 |
| INET | Lo0 / Lo1 | 192.0.2.1/32, 192.0.2.254/32 | test host, SLA beacon |
| SRV-WEB01 | Ethernet | 10.0.100.10/24, gw .1 | inside global 198.51.100.10 |
| MGMT-WS01 | Ethernet | 10.0.99.10/24, gw .1 | syslog collector |
| PC1 | eth0 | DHCP 10.0.10.21–254 | user |

### VLANs

| VLAN | Name | Subnet | Gateway | Ports (HQ-CSW1) |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | Gi1/0 |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | Gi1/2 |
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 | Gi1/1 |
| 666 | BLACKHOLE | — | — | all unused ports (shutdown) |

### BGP communities

| Community | Set by | Meaning |
|---|---|---|
| `64500:80` / `64501:80` | Customer | "Treat this route as backup" — provider sets LP 80 |
| `64500:100` / `64501:100` | Provider | Tag: learned from a customer (eligible for export to peers/transit) |

## 6. Device Configurations

All configurations are complete, written in `show running-config` style and use
`CHANGE_ME_LAB_ONLY` for every secret.

| Device | File | Highlights |
|---|---|---|
| HQ-R1 | [configs/HQ-R1.cfg](configs/HQ-R1.cfg) | eBGP ISP1 LP 200, anti-transit, BFD, IP SLA 10 + EEM, NAT, OSPF default metric 10 |
| HQ-R2 | [configs/HQ-R2.cfg](configs/HQ-R2.cfg) | eBGP ISP2, prepend ×3 + `64501:80`, IP SLA 20 + EEM, NAT, OSPF default metric 50 |
| HQ-CSW1 | [configs/HQ-CSW1.cfg](configs/HQ-CSW1.cfg) | SVIs, OSPF, DHCP for VLAN 10, hardened access ports |
| ISP1 | [configs/ISP1.cfg](configs/ISP1.cfg) | Customer community policy, valley-free export, default-originate |
| ISP2 | [configs/ISP2.cfg](configs/ISP2.cfg) | Same policy for AS 64501 |
| INET | [configs/INET.cfg](configs/INET.cfg) | Test host and SLA beacon |

### Key excerpt — anti-transit and inbound engineering (HQ-R2)

```text
ip as-path access-list 1 permit ^$
ip prefix-list PL-OWN-AGGREGATE seq 5 permit 198.51.100.0/24
!
route-map RM-ISP2-OUT permit 10
 match ip address prefix-list PL-OWN-AGGREGATE
 match as-path 1
 set as-path prepend 65001 65001 65001
 set community 64501:80
 set metric 100
```

Both `match` lines are in the same sequence, so both must be true (logical AND).
Anything not matched by sequence 10 hits the implicit deny at the end of the
route-map. `send-community` on the neighbor is mandatory — without it the
community is silently stripped (failure scenario FS-5).

### Key excerpt — blackhole detection (HQ-R1)

```text
ip sla 10
 icmp-echo 192.0.2.254 source-ip 203.0.113.2
 frequency 10
track 10 ip sla 10 reachability
 delay down 30 up 60
ip route 192.0.2.254 255.255.255.255 203.0.113.1 name SLA-BEACON-VIA-ISP1
event manager applet ISP1-UPSTREAM-DOWN
 event track 10 state down
 ...
 action 5.0 cli command "neighbor 203.0.113.1 shutdown"
```

The probe is sourced from the provider-assigned address so its reply returns over
ISP1 regardless of the BGP state. The `delay up 60` hysteresis prevents the
session from flapping when ISP1 transit is unstable.

## 7. Server Configurations

| Server | Script | Purpose |
|---|---|---|
| SRV-WEB01 | [servers/Install-PublicWebServer.ps1](servers/Install-PublicWebServer.ps1) | Static IP on VLAN 100, IIS with `/health.html`, host firewall (HTTP/HTTPS from any, RDP/ICMP from MGMT only) |
| MGMT-WS01 | [servers/Test-InternetEdgeFailover.ps1](servers/Test-InternetEdgeFailover.ps1) | Continuous probe to `192.0.2.1` and the beacon, outage-duration calculation, egress-hop trace, CSV export |

Both scripts support `-WhatIf` and `-Verbose`. Run them in an elevated
PowerShell 5.1 or 7 session:

```powershell
Set-ExecutionPolicy -Scope Process RemoteSigned
.\Install-PublicWebServer.ps1 -NewComputerName SRV-WEB01 -WhatIf
.\Install-PublicWebServer.ps1 -NewComputerName SRV-WEB01 -Verbose
Restart-Computer
```

**Syslog collector on MGMT-WS01.** Any RFC 5424/3164 receiver works (for example
the free Visual Syslog Server, or rsyslog inside WSL listening on UDP 514). Allow
UDP 514 inbound in Windows Defender Firewall from `10.0.0.0/16`:

```powershell
New-NetFirewallRule -Name CORP-SYSLOG-IN -DisplayName 'Syslog from network devices' `
    -Direction Inbound -Protocol UDP -LocalPort 514 -RemoteAddress 10.0.0.0/16 -Action Allow
```

## 8. Implementation Procedure

Build bottom-up and verify each phase before the next. Expected effort per phase
is shown in brackets.

1. **Simulated Internet** [30 min] — load `INET`, `ISP1`, `ISP2`. Verify
   `show ip bgp summary` on INET shows two established sessions and that ISP1
   and ISP2 peer with each other. The customer sessions stay `Idle`/`Active`.
2. **Core** [30 min] — load `HQ-CSW1`. Connect PC1 and confirm it gets a DHCP
   lease from `10.0.10.21` upwards.
3. **Edge interfaces and OSPF** [45 min] — paste the interface, OSPF and NAT
   sections of `HQ-R1` and `HQ-R2`. Verify `show ip ospf neighbor` (each edge has
   two FULL neighbours) and that both PAT loopbacks are in HQ-CSW1's table.
4. **iBGP** [20 min] — configure the iBGP neighbor statements first; check
   `show ip bgp summary` shows `10.0.0.1/10.0.0.2` established *before* adding
   eBGP. This proves loopback reachability through OSPF.
5. **eBGP with policy** [60 min] — build prefix-lists, AS-path ACL and
   route-maps **before** activating the eBGP neighbors, so no unfiltered update
   is ever sent. Then add the neighbors and `network 198.51.100.0 mask 255.255.255.0`
   plus the `Null0` anchor.
6. **Verify policy** [45 min] — on INET, `show ip bgp 198.51.100.0` must show the
   best path via ISP1 with AS path `64500 65001`. On ISP2, the path via peer ISP1
   must be best (LP 100) over the customer path (LP 80).
7. **Default distribution** [20 min] — `show ip route 0.0.0.0` on HQ-CSW1 must
   show `O*E1` via `10.255.0.1`.
8. **IP SLA, track and EEM** [30 min] — paste the SLA/track/EEM blocks. Verify
   `show ip sla statistics 10` returns `OK` and `show track 10` is `Up`.
9. **Management plane** [20 min] — generate RSA keys (`crypto key generate rsa
   modulus 2048`), confirm SSH from MGMT-WS01 works and from PC1 is refused.
10. **Servers** [45 min] — build SRV-WEB01 and MGMT-WS01 with the scripts.
11. **Testing** [3 h] — execute the test plan in section 11 and the failure
    scenarios in section 9; record actual results.
12. **Save and document** — `copy running-config startup-config` on all devices,
    fill in the as-built record in section 12.

## 9. Failure Scenarios

| ID | Failure | How to inject | Expected behaviour | Recovery time target |
|---|---|---|---|---|
| FS-1 | ISP1 access link down | `shutdown` on ISP1 Gi0/1 | BFD drops the session in ≤ 1 s; HQ-R1 withdraws its OSPF default; HQ-R2 installs the eBGP default and originates E1 metric 50; inbound converges once ISP1 withdraws the customer route and ISP2's customer path becomes best and is exported. | < 5 s outbound, < 30 s inbound |
| FS-2 | ISP1 upstream blackhole (link and BGP up, no transit) | On ISP1: `interface Gi0/0` `shutdown` (ISP1 loses INET but keeps CORP session) | IP SLA 10 fails; after `delay down 30` track 10 goes down; EEM shuts the ISP1 neighbor; traffic moves to ISP2; after ISP1 recovers, track up waits 60 s and re-enables the session. | < 60 s |
| FS-3 | HQ-R1 failure | Power off HQ-R1 | OSPF on HQ-CSW1 loses the HQ-R1 adjacency (dead interval 40 s; BFD for OSPF is an extension); iBGP to HQ-R1 drops; HQ-R2 originates default; PAT sessions via `.129` are lost (stateful) and users reconnect via `.130`. | ≤ 40 s (≤ 1 s with OSPF BFD) |
| FS-4 | Accidental transit (anti-transit filter removed) | On HQ-R2: `no match as-path 1` in `RM-ISP2-OUT` and change `PL-OWN-AGGREGATE` to `permit 0.0.0.0/0 le 24` | `show ip bgp neighbors 203.0.113.129 advertised-routes` now lists ISP1-learned prefixes (a leak). ISP2's customer filter `RM-CUSTOMER-CORP-IN` accepts only `198.51.100.0/24`, so the leak dies at ISP2 — demonstrating why both sides must filter. Without the provider filter, ISP2 would send traffic for ISP1's customers through CORP. Restore the original route-map. | n/a (prevented) |
| FS-5 | Community not sent | On HQ-R2: `no neighbor 203.0.113.129 send-community` | ISP2 no longer sees `64501:80`, assigns LP 120 to the customer route, prefers it over the peer path and exports it to INET; INET still prefers ISP1 (shorter AS path) but ISP2's own customers now enter via ISP2. Inbound policy partially broken. | Fix: restore `send-community`, `clear ip bgp 203.0.113.129 soft out` |
| FS-6 | iBGP session down | On HQ-R1: remove `network 10.0.0.1 0.0.0.0 area 0` | iBGP drops (loopback unreachable); HQ-R2 uses its own eBGP default (LP 100) and originates default; outbound still works but each edge only knows its own provider's routes. | Detect via syslog `%BGP-5-ADJCHANGE` |
| FS-7 | NAT role mistake | On HQ-R1: `interface Gi0/2` `ip nat inside` | Return traffic for `.129` arriving via ISP2 is no longer un-translated (inside→inside) — sessions break only when inbound traffic shifts to ISP2. | Restore `ip nat outside` |

Record each actual behaviour and timing in the test plan (section 11).

## 10. Troubleshooting

### Diagnostic flow

```mermaid
flowchart TD
    A["Users report no Internet"] --> B{"show ip route 0.0.0.0<br/>on HQ-CSW1"}
    B -- "no default" --> C{"show ip bgp 0.0.0.0<br/>on HQ-R1/HQ-R2"}
    C -- "no BGP default" --> D["show ip bgp summary<br/>check BFD, ACL, password"]
    C -- "BGP default present" --> E["show ip ospf database external<br/>default-information originate?"]
    B -- "default present" --> F{"ping 192.0.2.1 source Lo1<br/>on the edge"}
    F -- "fails" --> G["Upstream problem: show track, show ip sla statistics"]
    F -- "works" --> H["NAT: show ip nat translations,<br/>debug ip nat detailed + ACL"]
```

### Command reference

| Symptom | Command | What to look for |
|---|---|---|
| eBGP not established | `show ip bgp summary`, `show bfd neighbors`, `show logging \| include BGP` | `Active` + `%TCP-6-BADAUTH` = MD5 mismatch; ACL dropping TCP 179 |
| Wrong outbound provider | `show ip bgp 0.0.0.0`, `show ip bgp 192.0.2.0` | `>` best path should have `LocPrf 200` via 203.0.113.1 |
| Wrong inbound provider | On INET: `show ip bgp 198.51.100.0`; on ISP2: `show ip bgp 198.51.100.0` | ISP2 must prefer peer path LP 100 over customer LP 80; check `Community: 64501:80 64501:100` |
| What CORP advertises | `show ip bgp neighbors 203.0.113.1 advertised-routes` | Exactly one prefix, `198.51.100.0/24` |
| Policy change not visible | `clear ip bgp 203.0.113.1 soft out` / `soft in` | Route-refresh avoids a hard reset |
| Default missing in OSPF | `show ip ospf database external 0.0.0.0` | Advertising router 10.0.0.1 (normal) or 10.0.0.2 (failover) |
| Upstream blackhole logic | `show ip sla statistics 10`, `show track 10`, `show event manager history events` | Return code, track state changes, applet runs |
| NAT | `show ip nat translations`, `show ip nat statistics` | Inside/outside interface lists, hits on `ACL-NAT-INSIDE` |

### Representative output (HQ-R1, steady state)

```text
HQ-R1# show ip bgp
     Network          Next Hop            Metric LocPrf Weight Path
 *>  0.0.0.0          203.0.113.1                    200      0 64500 i
 * i                  10.0.0.2                 0    100      0 64501 i
 *>  192.0.2.0        203.0.113.1                    200      0 64500 64510 i
 * i                  10.0.0.2                 0    100      0 64501 64510 i
 *>  198.51.100.0/24  0.0.0.0                  0         32768 i
 * i                  10.0.0.2                 0    100      0 i
```

(Values such as timers and the exact set of provider prefixes will differ.)

## 11. Testing and Validation

| Test ID | Procedure | Expected result | Actual result |
|---|---|---|---|
| T06-01 | `show ip bgp summary` on HQ-R1 and HQ-R2 | eBGP and iBGP Established; ISP neighbor shows ~4 prefixes received | to be recorded by learner |
| T06-02 | `show ip bgp neighbors 203.0.113.1 advertised-routes` and same for `203.0.113.129` on HQ-R2 | Only `198.51.100.0/24`; never a provider prefix | to be recorded by learner |
| T06-03 | On INET `show ip bgp 198.51.100.0` | Best path `64500 65001`; ISP2 path absent while ISP1 healthy | to be recorded by learner |
| T06-04 | On ISP2 `show ip bgp 198.51.100.0` | Customer path LP 80 with communities `64501:80 64501:100`; peer path via ISP1 best | to be recorded by learner |
| T06-05 | `traceroute 192.0.2.1` from PC1 | Hops 10.0.10.1 → 10.255.0.1 → 203.0.113.1 | to be recorded by learner |
| T06-06 | `show ip nat translations` on HQ-R1 while PC1 pings 192.0.2.1 | Inside global `198.51.100.129` | to be recorded by learner |
| T06-07 | From INET: `telnet 198.51.100.10 80` (or HTTP client) | TCP connects; IIS health page | to be recorded by learner |
| T06-08 | FS-1 while running `Test-InternetEdgeFailover.ps1` | ≤ 5 lost probes; egress hop changes to 10.255.0.5 | to be recorded by learner |
| T06-09 | FS-2 | Track 10 down after ~30 s; EEM syslog message; traffic via ISP2; automatic recovery 60 s after ISP1 restored | to be recorded by learner |
| T06-10 | FS-3 | HQ-R2 originates default (`show ip ospf database external` adv router 10.0.0.2) | to be recorded by learner |
| T06-11 | FS-4 (in a maintenance window) | Leak visible in HQ-R2 advertised-routes; ISP2 `show ip bgp neighbors 203.0.113.130 routes` still shows only `198.51.100.0/24`; restore and `clear ip bgp 203.0.113.129 soft out` | to be recorded by learner |
| T06-12 | SSH to HQ-R1 from MGMT-WS01 and from PC1 | MGMT allowed; PC1 refused (`ACL-VTY-MGMT`) | to be recorded by learner |
| T06-13 | Syslog collector after FS-1 | `%BGP-5-ADJCHANGE` and `%BFD` messages received from HQ-R1 | to be recorded by learner |

Acceptance: all tests pass, and measured outage times meet BR-7.

## 12. Final Documentation

### As-built summary

| Item | Value |
|---|---|
| Enterprise ASN / prefix | AS 65001 / `198.51.100.0/24` (PI) |
| Providers | ISP1 AS 64500 (primary, link 203.0.113.0/30), ISP2 AS 64501 (backup, link 203.0.113.128/30) |
| Outbound policy | LP 200 from ISP1, LP 100 from ISP2 |
| Inbound policy | Prepend ×3 + `64501:80` toward ISP2; MED 50/100 (informational) |
| Anti-transit | `PL-OWN-AGGREGATE` + `ip as-path access-list 1 permit ^$` on both eBGP outbound route-maps |
| IGP | OSPF 1 area 0, MD5 authentication, point-to-point links, reference bandwidth 100 Gb/s |
| Default route | Conditional E1: HQ-R1 metric 10, HQ-R2 metric 50 |
| Health checks | IP SLA 10/20 → `192.0.2.254`, track delay down 30/up 60, EEM neighbor shutdown |
| NAT | PAT `.129` (HQ-R1) / `.130` (HQ-R2); static `10.0.100.10 ↔ 198.51.100.10` on both |
| Management | SSH v2 from `10.0.99.0/24`, syslog `10.0.99.10`, NTP from providers |

### Change log

| Version | Date | Author | Change |
|---|---|---|---|
| 1.0 | 2026-12-01 | Academy | Initial design and configurations (static review) |
| 1.1 | to be recorded by learner | | As-built corrections after lab execution |

### Runbook

**Planned maintenance on ISP1 (graceful drain).**

1. Announce the window; confirm ISP2 is healthy (`show track 20`, `show ip bgp summary`).
2. On HQ-R1 shift inbound first: add `set as-path prepend 65001 65001 65001 65001`
   to `RM-ISP1-OUT`, then `clear ip bgp 203.0.113.1 soft out`. Wait 2 minutes and
   confirm on INET that the best path is via ISP2.
3. Shift outbound: in `RM-ISP1-IN` set `local-preference 50`, `clear ip bgp 203.0.113.1 soft in`.
4. Shut the session: `neighbor 203.0.113.1 shutdown`. No user impact expected.
5. Reverse the steps in opposite order after the work; verify T06-03 and T06-05.

**Emergency: suspected route leak from CORP.** Immediately
`neighbor <isp> shutdown` on the leaking edge, inspect
`show ip bgp neighbors <isp> advertised-routes`, compare the route-map to the
baseline config in this repository, correct, then re-enable.

**Daily checks.** `show ip bgp summary` (prefix counts stable), `show track brief`,
syslog review for `ADJCHANGE`, `TRACK` and `EEM` events.

**Extension tasks.** Add IPv6 (`2001:db8:65::/48` PI) with the same policy;
enable `bfd` for OSPF on the core links; replace EEM with BGP conditional
advertisement (`advertise-map`/`non-exist-map`) for an active/standby design and
compare convergence.
