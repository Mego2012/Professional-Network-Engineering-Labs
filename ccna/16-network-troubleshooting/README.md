# Module 16 — Network Troubleshooting

**Scope:** Exam — CCNA 200-301 v1.1. Troubleshooting is not a single blueprint objective;
it is tested inside every "configure and verify" objective. This module teaches a repeatable
method and the command toolkit that ties Modules 01–15 together.

Good troubleshooters are not the ones who know the most commands; they are the ones who
follow a method, test one hypothesis at a time, and document what they did. This module
presents the structured process, the three classic approaches (bottom-up, top-down, divide
and conquer) plus follow-the-path and compare-configurations, and a layer-by-layer
checklist of symptoms and commands.

## Learning Objectives

- Apply a structured troubleshooting process: define, gather, analyse, eliminate, hypothesize, test, solve, document.
- Choose between bottom-up, top-down, divide-and-conquer, follow-the-path, swap-components and compare-configurations approaches.
- Use `ping`, extended ping, `traceroute`, `show` commands and `debug` safely to isolate faults layer by layer.
- Interpret interface status and error counters (up/down, administratively down, err-disabled, CRC, runts, late collisions).
- Diagnose Layer 2 issues: VLAN membership, trunk allowed/native VLANs, STP, duplex mismatch.
- Diagnose Layer 3 issues: addressing, gateways, routing table, OSPF adjacencies, ACLs, NAT.
- Verify client OS IP settings on Windows, macOS and Linux.
- Document the fault, root cause and fix in a ticket.

## Exam Mapping

| Blueprint (CCNA 200-301 v1.1) | Where it is exercised |
|---|---|
| 1.4 Identify interface and cable issues (collisions, errors, mismatch duplex and/or speed) | Layer 1 checklist |
| 1.10 Verify IP parameters for Client OS (Windows, Mac OS, Linux) | Host checks |
| 2.1 / 2.2 VLANs and trunks | Layer 2 checklist, Lab 16-01 faults 2–3, Lab 16-02 fault 2 |
| 3.1 / 3.2 Routing table and forwarding decision | Layer 3 checklist, Lab 16-02 fault 3, Lab 16-03 (AD, asymmetric routing) |
| 3.4 Single-area OSPFv2 | Lab 16-01 faults 5–6, Lab 16-03 tickets T1–T2 |
| 5.6 ACLs | Lab 16-01 fault 7, Lab 16-02 fault 4 |

## Key Concepts

### The structured process

```mermaid
flowchart LR
    A["1. Define the problem<br/>(who, what, when, since when, what changed)"] --> B["2. Gather information<br/>(show, ping, logs, users)"]
    B --> C["3. Analyse<br/>(compare with baseline/docs)"]
    C --> D["4. Eliminate<br/>possible causes"]
    D --> E["5. Propose hypothesis<br/>(most likely cause)"]
    E --> F["6. Test hypothesis<br/>(one change at a time,<br/>with rollback plan)"]
    F -- "not solved" --> B
    F -- "solved" --> G["7. Verify & document<br/>(root cause, fix, prevention)"]
```

Key habits:

- **Define the problem precisely.** "PC1 in VLAN 10 cannot open http://10.0.100.10 since this
  morning; PC2 can" is actionable; "the network is slow" is not.
- **Ask what changed.** Most outages follow a change. Logs (`show logging`), `show archive log
  config all` and change tickets are evidence.
- **Change one thing at a time** and re-test; otherwise you never learn the real root cause.
- **Have a baseline:** documentation, diagrams, known-good configs and normal counter values.
- **Document** the ticket even after a quick fix.

### Troubleshooting approaches

| Approach | How | Best when |
|---|---|---|
| Bottom-up | Start at Layer 1 and move up | Physical changes, new installs, many symptoms |
| Top-down | Start at the application and move down | One application fails, others work |
| Divide and conquer | Start at the middle (usually L3: ping) and go up or down depending on the result | Experienced engineers, unclear symptoms — the default for most tickets |
| Follow the traffic path | Check every device hop by hop from source to destination (and back) | Multi-hop issues, asymmetric routing, ACLs on the path |
| Compare configurations | Diff the faulty device against a working one or the last backup | Several similar devices, after a change |
| Swap components | Replace cable, SFP, port, device | Suspected hardware fault |

```mermaid
flowchart TD
    S["Divide and conquer:<br/>ping destination from source"] --> P{"Ping OK?"}
    P -- "Yes" --> UP["Problem is above L3:<br/>ACL on port, service down, DNS, application"]
    P -- "No" --> GW{"Ping default gateway?"}
    GW -- "No" --> L12["Local problem:<br/>host IP/mask/GW, access port VLAN, L1"]
    GW -- "Yes" --> TR["traceroute to destination<br/>— where does it stop?"]
    TR --> HOP["At last responding hop:<br/>routing table, next interface, ACL, return route"]
```

### Layer-by-layer checklist

**Layer 1 — physical**

| Symptom / output | Meaning | Action |
|---|---|---|
| `down/down` | No signal: cable, far end off/shutdown, wrong SFP | Check cabling, `show interfaces status` |
| `administratively down/down` | `shutdown` configured | `no shutdown` |
| `err-disabled` | Port security, BPDU guard, UDLD, EtherChannel misconfig | `show interfaces status err-disabled`, fix cause, `shut`/`no shut` |
| `up/down` | L1 OK but L2 keepalive/encapsulation problem (serial) | Check encapsulation, clocking |
| CRC / input errors rising | Bad cable, EMI, duplex mismatch | Replace cable, check duplex |
| Late collisions | Duplex mismatch (half-duplex side) or cable too long | Set both sides auto or same fixed values |
| Runts / giants | Collisions, MTU mismatch, faulty NIC | Check duplex, MTU |

**Layer 2 — data link**

| Check | Command |
|---|---|
| Port in the right VLAN, VLAN exists and is active | `show vlan brief`, `show interfaces Gi0/1 switchport` |
| Trunk up, allowed and native VLANs match both ends | `show interfaces trunk` |
| MAC learned on the expected port | `show mac address-table address <mac>` |
| STP state (blocking where expected) | `show spanning-tree vlan 10` |
| Neighbors as documented | `show cdp neighbors`, `show lldp neighbors` |
| EtherChannel bundled | `show etherchannel summary` |

**Layer 3 — network**

| Check | Command |
|---|---|
| Interface addresses and status | `show ip interface brief`, `show ipv6 interface brief` |
| Correct mask / subnet on both ends | `show running-config interface Gi0/1` |
| Route to destination **and back** | `show ip route <dest>`, on every hop |
| Dynamic routing healthy | `show ip ospf neighbor`, `show ip protocols` |
| ARP resolution | `show ip arp`, `show arp` (host) |
| ACLs on the path | `show ip interface | include access list`, `show access-lists` |
| NAT | `show ip nat translations` |

**Layer 4–7** — service listening, DNS resolving (`nslookup`), firewall/ACL ports, application logs.

### The tools

| Tool | Notes |
|---|---|
| `ping` | `!` reply, `.` timeout, `U` unreachable (an ICMP unreachable was received), `M` could not fragment, `&` TTL expired |
| Extended ping | `ping` with no argument: set source interface, size, DF bit, repeat count — essential to test the **return** route for a specific subnet |
| `traceroute` | Shows the last router that responded; `* * *` means no reply (filtered or loss) |
| `show` commands | Safe; start here |
| `debug` | CPU-intensive; scope it (ACL, interface), use `terminal monitor` over SSH, and `undebug all` immediately after |
| Packet capture | `monitor capture` (IOS-XE), SPAN to a sniffer, Wireshark |
| Client OS | Windows `ipconfig /all`, `route print`, `arp -a`, `tracert`; macOS `ifconfig`, `netstat -rn`, `networksetup -getinfo Wi-Fi`; Linux `ip addr`, `ip route`, `ip neigh`, `resolvectl status` |

### Documenting a ticket

Record: symptom as reported, scope (who/what is affected), evidence collected, root cause,
fix applied (exact commands), verification, and preventive action. The academy's
[troubleshooting engine](../../troubleshooting/README.md) uses this format; see the
[ticket template](../../docs/conventions/TROUBLESHOOTING-TEMPLATE.md).

## Configuration Reference

These are diagnostic commands rather than configuration; run them in exec mode.

```text
! --- Extended ping from a specific source (tests the return route) ---
R1# ping 10.0.100.10 source GigabitEthernet0/0.10 repeat 20 size 1400 df-bit
!
! --- Traceroute with numeric output ---
R1# traceroute 10.0.100.10 numeric
!
! --- Scoped debugging ---
R1# configure terminal
R1(config)# access-list 199 permit icmp host 10.0.10.10 host 10.0.100.10
R1(config)# end
R1# debug ip packet 199 detail
R1# undebug all
!
! --- Filtering output ---
R1# show running-config | section router ospf
R1# show ip route | include ^O
R1# show interfaces | include line protocol|CRC|duplex
R1# show logging | include UPDOWN|ADJCHG
!
! --- What changed? (requires "archive / log config / logging enable") ---
R1# show archive log config all
```

Change logging, which records every configuration command with the user who entered it:

```text
archive
 log config
  logging enable
  notify syslog contenttype plaintext
  hidekeys
```

## Verification Commands

| Command | Layer | What to look for |
|---|---|---|
| `show interfaces status` | 1–2 | connected/notconnect/err-disabled, VLAN, duplex, speed |
| `show interfaces Gi0/1` | 1–2 | line protocol, input/CRC errors, collisions, duplex |
| `show vlan brief` | 2 | VLAN exists, access port membership |
| `show interfaces trunk` | 2 | Mode on, native VLAN, allowed and forwarding VLANs |
| `show mac address-table` | 2 | Which port a host is learned on |
| `show spanning-tree vlan X` | 2 | Root bridge, port roles/states |
| `show ip interface brief` | 3 | Addresses, up/up |
| `show ip route x.x.x.x` | 3 | Longest match, next hop, outgoing interface |
| `show ip ospf neighbor` / `show ip ospf interface brief` | 3 | Adjacency state, area, passive interfaces |
| `show ip protocols` | 3 | Networks, passive interfaces, router ID |
| `show access-lists` | 3–4 | Hit counters on deny lines |
| `show logging` | all | Recent events with timestamps |

## Troubleshooting

Common multi-symptom patterns:

| Reported symptom | Typical root causes | First commands |
|---|---|---|
| "One user cannot reach anything" | Cable/port, wrong access VLAN, port security, host IP/GW | `show interfaces status`, `show port-security interface`, host `ipconfig` |
| "A whole VLAN cannot reach other VLANs" | Trunk not allowing the VLAN, router subinterface down/wrong tag, SVI down | `show interfaces trunk`, `show ip interface brief` |
| "Remote site unreachable, local fine" | Routing neighbor down, missing route, ACL on WAN | `show ip route`, `show ip ospf neighbor`, traceroute |
| "Ping works, web does not" | ACL on TCP port, server service down, DNS | `show access-lists`, telnet to port 80, `nslookup` |
| "Intermittent / slow" | Duplex mismatch, errors, STP topology changes, congestion | `show interfaces` counters, `show spanning-tree detail` |
| "Worked until yesterday's change" | The change | `show archive log config all`, compare configs |

## Knowledge Check

**Q1.** You ping the destination successfully, but the web application fails. Which troubleshooting approach just told you something, and where do you look next?

<details><summary>Answer</summary>

Divide and conquer starting at Layer 3. Since L3 works, look upward: ACLs filtering TCP 80/443, the server service, DNS resolution, the application.

</details>

**Q2.** An interface shows `administratively down, line protocol is down`. What is the cause?

<details><summary>Answer</summary>

The interface is shut down by configuration (`shutdown`). Apply `no shutdown`.

</details>

**Q3.** What does a rising late-collision counter on a full-duplex link usually indicate?

<details><summary>Answer</summary>

A duplex mismatch: the counting side is in half duplex while the other side is full duplex (or the cable exceeds length limits).

</details>

**Q4.** Why use an extended ping with a source interface instead of a normal ping from a router?

<details><summary>Answer</summary>

A normal ping is sourced from the outgoing interface address. Specifying the LAN interface as source tests that the remote device has a return route to that LAN — the path real user traffic needs.

</details>

**Q5.** Two OSPF routers on the same /30 show no neighbor. Name three configuration causes.

<details><summary>Answer</summary>

Area mismatch, interface configured as passive, hello/dead timer mismatch (also: authentication mismatch, subnet/mask mismatch, ACL blocking protocol 89, interface not enabled for OSPF).

</details>

**Q6.** An access port shows `Access Mode VLAN: 30 (Inactive)`. What is wrong?

<details><summary>Answer</summary>

VLAN 30 does not exist in the switch's VLAN database (or is suspended). Create the VLAN.

</details>

**Q7.** In ping output, what does `U` mean?

<details><summary>Answer</summary>

An ICMP destination unreachable message was received from a router (e.g. no route, or an ACL with ICMP unreachables enabled).

</details>

**Q8.** What is the main risk of `debug ip packet` on a production router and how do you mitigate it?

<details><summary>Answer</summary>

It can overload the CPU (process-switches debugged traffic) and flood the console. Limit it with an ACL, log to buffer/monitor rather than console, and turn it off with `undebug all` immediately.

</details>

**Q9.** Which approach is best after a configuration change on one of ten identical branch routers broke that branch?

<details><summary>Answer</summary>

Compare configurations — diff the broken router against a working branch or against its last archived configuration.

</details>

**Q10.** A Windows client shows IPv4 address 169.254.23.4. What does that tell you?

<details><summary>Answer</summary>

It is an APIPA address: the client did not receive a DHCP lease. Check DHCP server, relay (`ip helper-address`), VLAN membership and snooping.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [Lab 16-02 — Structured troubleshooting basics: one fault per layer](labs/ccna-lab-16-02-layered-fault-isolation/README.md) | Fundamentals | Guided bottom-up method on a 5-node network with exactly one fault at Layers 1, 2, 3 and 4 |
| [Lab 16-03 — Troubleshooting toolkit: ping, traceroute, debug, IP SLA and tickets](labs/ccna-lab-16-03-tools-sla-ticketing/README.md) | Intermediate | Three sequential tickets (unadvertised LAN, passive primary link, asymmetric static) solved with extended ping, two-way traceroute, filtered debug and IP SLA, documented as tickets |
| [Lab 16-01 — Structured multi-fault troubleshooting (L1–L4)](labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md) | Advanced | Seven simultaneous faults across cabling/shutdown, VLANs, trunks, addressing, OSPF and ACLs |

Recommended order: 16-02 → 16-03 → 16-01 (the lab numbers reflect the order in which the labs were written).

More practice: [troubleshooting tickets](../../troubleshooting/README.md) and
[ENARSI 10 — Advanced Troubleshooting](../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/README.md).

### References

- Cisco — Troubleshooting Switch Port and Interface Problems: <https://www.cisco.com/c/en/us/support/docs/lan-switching/8021q/12014-troubleshoot-switch-port-interface.html>
- Cisco — Understanding the Ping and Traceroute Commands: <https://www.cisco.com/c/en/us/support/docs/ios-nx-os-software/ios-software-releases-121-mainline/12778-ping-traceroute.html>
- Cisco — Important Information on Debug Commands: <https://www.cisco.com/c/en/us/support/docs/dial-access/integrated-services-digital-networks-isdn-channel-associated-signaling-cas/10374-debug.html>

## ملخص بالعربية

استكشاف الأعطال يحتاج إلى منهجية وليس إلى حفظ الأوامر فقط. الخطوات: تحديد المشكلة بدقة (من؟ ماذا؟ منذ متى؟ ما الذي تغيّر؟)،
جمع المعلومات، التحليل والمقارنة مع الوضع الطبيعي، استبعاد الأسباب، وضع فرضية، اختبارها بتغيير واحد في كل مرة، ثم التوثيق.

- **الطرق:** من الأسفل للأعلى (Bottom-up) بدءاً بالطبقة الفيزيائية، ومن الأعلى للأسفل (Top-down) بدءاً بالتطبيق، و"فرّق تسد" (Divide and Conquer)
  بالبدء بـ ping في الطبقة الثالثة، وتتبع مسار الحزمة (Follow the Path) جهازاً بعد جهاز، ومقارنة الإعدادات مع جهاز سليم.
- **الطبقة الأولى:** حالة الواجهة (down، administratively down، err-disabled) وعدادات الأخطاء مثل CRC وLate Collisions التي تدل على عدم تطابق Duplex.
- **الطبقة الثانية:** عضوية الـ VLAN، والـ Trunk والـ VLANs المسموح بها والـ Native VLAN، وجدول MAC، وحالة STP.
- **الطبقة الثالثة:** العناوين والأقنعة، والبوابة الافتراضية، وجدول التوجيه في الاتجاهين، وجيران OSPF، وقوائم ACL، وNAT.
- **الأدوات:** `ping` الموسّع مع تحديد المصدر، و`traceroute`، وأوامر `show`، و`debug` بحذر مع تحديده بـ ACL.
- **التوثيق:** سجل العَرَض، والسبب الجذري، والإصلاح، والتحقق، والإجراء الوقائي.
