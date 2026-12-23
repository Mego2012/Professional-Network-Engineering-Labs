# Module 10 — Advanced Troubleshooting Methodology

**Scope:** Exam — ENARSI 300-410 v1.1 (all domains; troubleshooting is the verb in most objectives)

The ENARSI exam and real operations share one property: the fault is rarely where
the symptom appears. This module turns the protocol knowledge of Modules 01–09
into a repeatable method — structured approaches, the right show/debug commands,
safe debugging, and documentation — and finishes with a multi-protocol capstone lab
with ten injected faults.

## Learning Objectives

- Apply structured troubleshooting approaches (top-down, bottom-up, divide-and-conquer, follow-the-path, compare-configurations, swap-components) and choose the right one for a ticket.
- Build a ticket workflow: define the problem, gather facts, form and test hypotheses, fix, verify, document.
- Use a layered command set to isolate faults across L1–L3, IGPs, BGP, redistribution, overlays and ACLs.
- Use debugs safely: conditional debugs, buffered logging, `terminal monitor`, rate limits.
- Use embedded tools: `ping`/`traceroute` with source and DF bit, extended ping sweeps, `show ip cef exact-route`, packet captures (EPC), `show tech` sections.
- Interpret administrative distance, longest match and recursive lookups when several sources compete for a prefix.
- Troubleshoot interactions: ACLs blocking routing protocols, redistribution hiding IGP faults, overlays depending on underlays.

## Exam Mapping

| ENARSI v1.1 objective | Where practised |
|---|---|
| 1.1–1.11 Layer 3 troubleshooting | Capstone tickets T1–T4, T8, T9 |
| 2.3 DMVPN | Capstone tickets T5–T7 |
| 3.2 ACLs | Capstone tickets T5, T10 |
| 4.3 Logging and debugs | Debugging section |
| 4.7 Catalyst Center (DNA Center) Assurance — connectivity, monitoring, device health, network health | [Assurance-driven troubleshooting](#assurance-driven-troubleshooting-catalyst-center--dna-center) and labs 10-02 to 10-04 |

## Key Concepts

### Structured approaches

| Approach | Start at | Use when |
|---|---|---|
| Top-down | Application (L7) | One application fails, others work |
| Bottom-up | Physical (L1) | Interface errors, new cabling, "nothing works" |
| Divide and conquer | L3 (ping) then up or down | Most routing tickets — fastest general method |
| Follow the path | Source → destination hop by hop | Asymmetric or partial reachability |
| Compare configurations | Working vs broken device | Templates, sister sites, "it used to work" |
| Swap components | Replace hardware/links | Suspected hardware fault |

### Ticket workflow

```mermaid
flowchart LR
    A[Define problem<br/>who, what, since when] --> B[Gather facts<br/>show, logs, baselines]
    B --> C[Hypothesis]
    C --> D[Test hypothesis<br/>one change at a time]
    D -- disproved --> C
    D -- confirmed --> E[Implement fix<br/>with rollback plan]
    E --> F[Verify<br/>original symptom + side effects]
    F --> G[Document<br/>root cause, change, lessons]
```

Rules that save time in the exam and in production:

- Reproduce the symptom yourself with the user's **source** address (`ping x source y`). Many "routing" problems are return-path problems.
- Ask "what changed?" and check `show archive log config all` / change records.
- Change one variable at a time and keep a rollback (`archive`, `configure replace`).
- Verify the original symptom **and** collateral damage after every fix.

### Layered fault isolation command set

| Layer / component | Commands | Typical evidence |
|---|---|---|
| Physical / data link | `show interfaces`, `show interfaces counters errors`, `show cdp neighbors` | CRC, input errors, err-disabled, duplex |
| IP | `show ip interface brief`, `show ip interface`, `show arp` | Wrong mask, ACL applied, ARP incomplete |
| Forwarding | `show ip route x`, `show ip cef x detail`, `show ip cef exact-route src dst` | Longest match, recursive next hop, load-share choice |
| OSPF | `show ip ospf neighbor`, `... interface brief`, `... database`, `debug ip ospf adj` | State, area, network type, LSAs |
| EIGRP | `show ip eigrp neighbors`, `... topology all-links`, `show ip protocols` | AS, K values, stub, FS |
| BGP | `show ip bgp summary`, `show ip bgp x`, `... neighbors x advertised-routes` | State, next hop, attributes, policy |
| Redistribution | `show ip route x` (tag, "Redistributing via"), `show ip ospf database external` | Source, seed metric, tags |
| Overlays | `show dmvpn`, `show ip nhrp`, `show crypto isakmp sa`, `show crypto ipsec sa` | Registration, SA, encaps/decaps |
| Filters | `show access-lists`, `show ip interface x \| i access list`, `show route-map` | Hit counts, applied direction |
| Services | `show ip dhcp binding`, `show ip sla statistics`, `show logging` | Leases, return codes, events |

### Administrative distance and route selection checklist

1. Longest prefix match wins, regardless of source.
2. Same prefix length: lowest AD wins (connected 0, static 1, eBGP 20, EIGRP 90, OSPF 110, EIGRP EX 170, iBGP 200).
3. Same source: protocol metric (and ECMP / variance).
4. A floating static (AD > dynamic) appears only when the dynamic route disappears.
5. A route whose next hop resolves recursively through itself (or through a tunnel it builds) is rejected.

### Safe debugging

```text
service timestamps debug datetime msec localtime
logging buffered 128000 debugging
no logging console                 ! avoid console flood
debug condition ip 10.1.10.20      ! limit to one host
debug ip packet 100 detail         ! with ACL 100 matching only the flow
show logging | include IP:
undebug all
```

`debug ip packet` sees only **process-switched** packets — CEF-switched transit
traffic is invisible unless you debug at the destination or use Embedded Packet
Capture (`monitor capture CAP interface Gi0/1 both match ipv4 host 10.1.10.20 any`).

### Interaction patterns to recognise

| Pattern | Example |
|---|---|
| Underlay breaks overlay | ACL blocks ESP → DMVPN down → EIGRP over the tunnel down → branch routes missing in OSPF |
| Filter breaks control plane | Edge ACL without TCP 179 → BGP Idle/Active; ACL without OSPF → no adjacency |
| Redistribution masks IGP faults | Route present as E2 from another boundary router while the native path is broken |
| AD hides the intended path | Static route with AD 1 overrides the dynamic path after a maintenance window |
| Policy without soft reset | New route map "does not work" |
| MTU | Small pings work, applications hang — tunnels, MPLS, PPPoE |

### Assurance-driven troubleshooting (Catalyst Center / DNA Center)

Cisco DNA Center was renamed **Catalyst Center** (release 2.3.7 onwards); the exam blueprint still says DNA Center.
Assurance is the part of the controller that turns telemetry into scores, issues and guided checks. For the exam you
must be able to read its views and use them to decide *where* to troubleshoot, then confirm on the CLI.

**Where the data comes from.** The appliance collects from managed devices with SNMP and SSH/NETCONF (inventory and
configuration), syslog and SNMP traps (events), streaming telemetry (model-driven telemetry on IOS XE), NetFlow /
AVC (application experience) and, for wireless, the controller's own telemetry. A device that the appliance cannot
reach or authenticate to becomes **Unreachable / No Health** — a monitoring problem, not necessarily a network
outage. Always check `Inventory → Reachability / Last Sync Status` before trusting a health score.

**Scores (1–10) and bands.**

| Score | Band (colour) | Meaning |
|---|---|---|
| 8–10 | Good (green) | Within thresholds |
| 4–7 | Fair (orange/yellow) | At least one KPI degraded |
| 1–3 | Poor (red) | At least one KPI critical |
| 0 / blank | No health (grey) | Not reachable or no data |

| Score | How it is computed (model taught here; check your release notes) |
|---|---|
| Device health | The **lowest** of the device's KPI sub-scores: reachability, CPU, memory, interface link errors/discards, plus role-specific KPIs (for example, for routers BGP/OSPF/EIGRP neighbor or WAN link KPIs; for wireless controllers free timers and packet pool; for APs radio utilisation, interference, noise). Unreachable → no health. |
| Network health | Percentage of devices (of those with a score) whose device health is Good, per site and per device category (access, distribution, core, router, wireless). |
| Client health | Per client: onboarding score (association, authentication, DHCP) and, once onboarded, connectivity score (RSSI/SNR for wireless, link errors for wired); per site: percentage of Good clients. |
| Application health | Per application: throughput, latency, packet loss, jitter from NetFlow/AVC (needs flow export from the devices). |

**Issues.** When a KPI crosses a threshold or an event pattern matches a rule, Assurance raises an **issue** with a
priority (P1 critical … P4 low), a category (availability, connectivity, onboarding, utilisation, device), impacted
devices/clients and **suggested actions** — guided CLI checks the appliance can run (for example
`show ip ospf neighbor`, `show interfaces`). Issue examples relevant to ENARSI: device unreachable, interface down,
BGP/OSPF/EIGRP adjacency failure, high CPU/memory, DHCP/AAA failures during client onboarding, WAN link
utilisation high. AI-driven issues compare against a learned baseline instead of a static threshold.

**Path trace (flow analysis).** From a source IP to a destination IP (optionally port/protocol) the appliance
computes the hop-by-hop path from its own topology and routing data and overlays **ACL trace** (which ACL entry
permits or denies the flow on each interface), interface statistics, QoS and device statistics. It is a model
calculation, not a probe: it is only as current as the last collection, and it shows the *expected* path. Confirm a
suspicious hop with `traceroute`, `show ip cef exact-route`, `show access-lists` and counters on the device.

**Intent API (northbound REST).** The same views are available as JSON:

| Purpose | Method and path |
|---|---|
| Token (Basic authentication) | `POST /dna/system/api/v1/auth/token` → `{"Token": "..."}`, then header `X-Auth-Token` |
| Network health | `GET /dna/intent/api/v1/network-health` |
| Device health | `GET /dna/intent/api/v1/device-health` |
| Client health | `GET /dna/intent/api/v1/client-health` |
| Site health | `GET /dna/intent/api/v1/site-health` |
| Issues | `GET /dna/intent/api/v1/issues` (filters such as `priority`, `issueStatus`, `siteId`) |
| Path trace | `POST /dna/intent/api/v1/flow-analysis`, then `GET /dna/intent/api/v1/flow-analysis/{flowAnalysisId}` |

**Method.** (1) Start at network or client health to see *which site and which category* is red. (2) Drill into
device health and read the **KPI that sets the score** (the minimum). (3) Read open issues for that device or site
and their suggested actions. (4) Use path trace for a failing user flow. (5) Confirm on the CLI with the layered
command set above and fix. (6) Watch the score recover over the next collection interval — scores lag the fix by
minutes, so verify on the device first.

| Assurance symptom | First CLI check |
|---|---|
| Device "Unreachable" but users fine | SNMP/SSH credentials and ACLs toward the appliance, `show snmp`, `show access-lists`, `show ip ssh` |
| Device health Poor, CPU KPI | `show processes cpu sorted`, `show processes cpu history` |
| Interface link-error KPI | `show interfaces counters errors`, `show interfaces \| include CRC\|errors` |
| Routing-protocol issue (BGP/OSPF/EIGRP) | `show ip bgp summary`, `show ip ospf neighbor`, `show ip eigrp neighbors` |
| Client onboarding: DHCP | `show ip dhcp binding`, helper address, `show ip dhcp server statistics` |
| Path trace shows ACL DENY | `show access-lists <name>` hit counters, `show ip interface <if> \| include access list` |
| Application health missing | `show flow exporter statistics`, `show flow monitor` |

Platform note: Assurance needs a Catalyst Center appliance (physical or virtual) and supported devices (Catalyst
9000, ISR 4000, Catalyst 8000, IOS XE). IOSv cannot be managed by it; labs 10-02 to 10-04 therefore pair
representative controller JSON with IOSv devices that show the same faults on the CLI.

## Configuration Reference

Useful configuration for troubleshooting readiness:

```text
archive
 log config
  logging enable
  notify syslog contenttype plaintext
  hidekeys
 path flash:archive-
 write-memory
!
ip access-list extended DBG-FLOW
 permit ip host 10.1.10.20 host 10.0.100.10
 permit ip host 10.0.100.10 host 10.1.10.20
!
monitor capture CAP access-list DBG-FLOW interface GigabitEthernet0/1 both
monitor capture CAP buffer size 2
! exec: monitor capture CAP start / stop ; show monitor capture CAP buffer brief
!
configure replace flash:archive-1 list   ! exec: roll back with a diff list
```

## Verification Commands

| Goal | Command |
|---|---|
| Test the user's path with the user's source | `ping 10.0.100.10 source 10.1.10.1 repeat 100` |
| MTU along a path | `ping 10.2.10.1 size 1500 df-bit` / extended ping sweep |
| Path actually chosen by CEF | `show ip cef exact-route 10.1.10.20 10.0.100.10` |
| Recent changes | `show archive log config all` |
| Compare to baseline | `show running-config \| section router`, `show ip route summary` |
| Log correlation | `show logging \| include %` with timestamps |
| Control-plane drops | `show ip traffic`, `show policy-map control-plane` |

## Troubleshooting

Ticket-style quick reference for multi-protocol symptoms:

| Symptom | First command | Likely layer | Next step |
|---|---|---|---|
| One site cannot reach anything | `show ip route` on site router | Default/summary route missing | Check IGP neighbor, DMVPN, default-information |
| Branch reaches HQ, not other branch | `traceroute` from branch | Overlay routing (split horizon / phase 3) | `show ip route nhrp`, hub redirect |
| BGP peer Idle | `show ip bgp summary` | L3 reachability or ACL on TCP 179 | `show access-lists` on edge |
| Prefix in topology table but not in RIB | `show ip route x longer` | AD conflict / distribute-list | `show ip protocols` |
| Intermittent reachability every few minutes | `show ip route x` repeated, `debug ip routing` | Redistribution feedback or flapping neighbor | Tags, `show log` |
| Works for small packets only | `ping size df-bit` | MTU | Tunnel `ip mtu`, `adjust-mss` |
| Management access denied | `show access-lists`, `show line` | VTY ACL / AAA | `debug aaa authentication` |
| Changes "not applied" | `show ip bgp x` | Missing soft reset / wrong direction | `clear ip bgp x soft` |

## Knowledge Check

**Q1.** Which troubleshooting approach is usually fastest for a routing ticket, and why?

<details><summary>Answer</summary>

Divide and conquer, starting with a sourced ping/traceroute at Layer 3: it immediately tells you whether to look down (connectivity) or up (services/applications).

</details>

**Q2.** Why might `debug ip packet` show nothing for traffic passing through a router?

<details><summary>Answer</summary>

Transit traffic is CEF-switched; `debug ip packet` only sees process-switched packets. Use EPC or debug on the end host/router.

</details>

**Q3.** A route is learned via EIGRP (internal) and OSPF for the same /24. Which is installed?

<details><summary>Answer</summary>

EIGRP internal (AD 90) over OSPF (110), given identical prefix length.

</details>

**Q4.** A /24 OSPF route and a /16 static route cover a destination. Which is used?

<details><summary>Answer</summary>

The /24: longest match is evaluated before AD.

</details>

**Q5.** What is the purpose of `debug condition`?

<details><summary>Answer</summary>

It filters debug output to a specific interface, IP address, username or other condition, reducing CPU load and noise.

</details>

**Q6.** After fixing a fault, what must you verify besides the original symptom?

<details><summary>Answer</summary>

That nothing else broke (collateral effects), and that the fix persists (saved configuration, documented change).

</details>

**Q7.** Which command shows which of several ECMP paths CEF uses for a specific flow?

<details><summary>Answer</summary>

`show ip cef exact-route <src> <dst>`.

</details>

**Q8.** Why should you always ping with a source address when troubleshooting?

<details><summary>Answer</summary>

The default source is the egress interface, whose subnet may be routed differently; sourcing from the user's subnet tests the real return path.

</details>

**Q9.** A router shows device health 3 while CPU is 10, memory 9 and interface link errors 3. What sets the score
and what do you check first?

<details><summary>Answer</summary>

Device health is the lowest KPI sub-score, so the interface link-error KPI (3) sets it. Check
`show interfaces counters errors` / CRC and input errors on the interfaces named in the issue.

</details>


## Labs

| Lab | Level | Topic |
|---|---|---|
| [enarsi-lab-10-02-assurance-health-scores](labs/enarsi-lab-10-02-assurance-health-scores/README.md) | Fundamentals | Read network, device and client health JSON, find the KPI that sets each score, prepare IOSv devices for assurance collection and confirm KPIs on the CLI |
| [enarsi-lab-10-03-assurance-issues-path-trace](labs/enarsi-lab-10-03-assurance-issues-path-trace/README.md) | Intermediate | Correlate Assurance issues and a path-trace result with a faulty IOSv network (OSPF MTU, ACL deny, DHCP helper), fix and compare after-fix data |
| [enarsi-lab-10-01-capstone-troubleshooting](labs/enarsi-lab-10-01-capstone-troubleshooting/README.md) | Advanced | Ten tickets across OSPF, EIGRP, BGP, redistribution, DMVPN and ACLs |
| [enarsi-lab-10-04-assurance-triage-automation](labs/enarsi-lab-10-04-assurance-triage-automation/README.md) | Advanced | Python triage of Intent API health/issue data (offline fixtures or live), separating monitoring gaps from real faults, multi-fault root cause on IOSv |

Previous: [09 — Infrastructure Services and Security](../09-infrastructure-services-and-security/README.md) · Start: [01 — Advanced OSPF](../01-advanced-ospf/README.md)

### References

- Cisco, *Embedded Packet Capture Configuration Guide* — https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/epc/configuration/15-mt/epc-15-mt-book.html
- Cisco, *Configuration Replace and Configuration Rollback* — https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/config-mgmt/configuration/15-mt/config-mgmt-15-mt-book.html
- Cisco, *Understanding the Ping and Traceroute Commands* — https://www.cisco.com/c/en/us/support/docs/ios-nx-os-software/ios-software-releases-121-mainline/12778-ping-traceroute.html
- RFC 1812 — Requirements for IP Version 4 Routers: https://www.rfc-editor.org/rfc/rfc1812

## ملخص بالعربية

استكشاف الأعطال المتقدم يعتمد على منهجية منظمة: تعريف المشكلة بدقة، ثم جمع الحقائق، ثم وضع فرضية واختبارها بتغيير واحد في كل مرة، ثم تطبيق الحل مع خطة تراجع، والتحقق من زوال العرض وعدم ظهور آثار جانبية، وأخيراً التوثيق. من الطرق الشائعة: من الأعلى إلى الأسفل، ومن الأسفل إلى الأعلى، و"فرّق تسد" بدءاً من الطبقة الثالثة وهي الأسرع غالباً، وتتبع المسار، ومقارنة الإعدادات.

يجب دائماً اختبار الاتصال بعنوان مصدر المستخدم لأن كثيراً من المشاكل تكون في مسار العودة. عند اختيار المسار يُطبق أولاً أطول تطابق للبادئة ثم المسافة الإدارية ثم مقياس البروتوكول. يجب استخدام أوامر debug بحذر مع `debug condition` وتسجيلها في الذاكرة بدلاً من الكونسول، مع العلم أن `debug ip packet` لا يرى الحزم التي تمر عبر CEF. ومن أنماط التداخل المهمة: تعطل الشبكة الأساسية يُسقط النفق وما فوقه، وقوائم ACL قد تمنع بروتوكولات التوجيه نفسها، وإعادة التوزيع قد تخفي أعطال IGP.
