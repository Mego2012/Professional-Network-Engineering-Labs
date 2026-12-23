# Lab 14-09 — Layered Threat Defense at the Edge: Zone-Based Firewall, Anti-Spoofing and the Gap to an NGFW

**Scope:** Exam — ENCOR 350-401 v1.2

| Item | Value |
|---|---|
| Lab ID | `encor-lab-14-09-zbfw-layered-threat-defense` |
| Track / Module | CCNP ENCOR — [14 Network Security](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Catalyst 8000V 17.x with ZBFW (CML reference image), 3 × Ubuntu with nginx/sshd/hping3/nmap (free). 4 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 5.4.a Threat defense, 5.4.c Next-generation firewall |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Design a threat-defense layering for a small edge: anti-spoofing ACL → stateful zone firewall → hardened control plane → logging.
- Configure the IOS XE Zone-Based Policy Firewall with INSIDE, DMZ, OUTSIDE and the self zone, using inspect, pass and drop actions.
- Verify stateful behaviour: return traffic is allowed only for sessions that were inspected.
- Apply half-open session limits and observe them during a SYN flood; read audit-trail and dropped-packet logs.
- Prove the limit of port-based inspection (SSH tunnelled over TCP 443) and turn the gap into an NGFW requirements table.

## 2. Scenario

A branch office publishes a web server and lets users browse the Internet. The budget does not yet include a
dedicated firewall, so the edge router must provide stateful protection now. Management also asks what an
NGFW would add, because a consultant claims "the router already does that". You build the zone firewall,
attack it, and deliver a fact-based comparison.

## 3. Required Devices

| Device | Role | Suggested image | Qty |
|---|---|---|---|
| R1 | Edge router, ZBFW | Catalyst 8000V 17.x (CML reference platform). IOSv also supports ZBFW with slightly different output | 1 |
| PC1 | Inside user | Ubuntu 22.04/24.04 with `curl`, `openssh-client` (free) | 1 |
| SRV-WEB | DMZ server | Ubuntu 22.04/24.04 with `nginx` (HTTPS self-signed) and `openssh-server` (free) | 1 |
| INET | Internet host, attacker | Ubuntu 22.04/24.04 with `hping3`, `nmap`, `nginx`, `openssh-server` (free) | 1 |

## 4. Topology

```mermaid
flowchart LR
    INET["INET 203.0.113.2<br/>zone: (Internet)"] -- "Gi1 203.0.113.0/30<br/>OUTSIDE + anti-spoof ACL" --- R1["R1 ZBFW<br/>zones INSIDE / DMZ / OUTSIDE / self"]
    R1 -- "Gi2 10.0.10.0/24<br/>INSIDE" --- PC1["PC1 10.0.10.10"]
    R1 -- "Gi3 10.0.50.0/24<br/>DMZ" --- WEB["SRV-WEB 10.0.50.10<br/>HTTPS 443, SSH 22"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Zone / notes |
|---|---|---|---|
| R1 | Gi1 | 203.0.113.1/30 | OUTSIDE |
| R1 | Gi2 | 10.0.10.1/24 | INSIDE |
| R1 | Gi3 | 10.0.50.1/24 | DMZ |
| R1 | Lo0 | 10.0.0.1/32 | self |
| PC1 | eth0 | 10.0.10.10/24 | gw 10.0.10.1 |
| SRV-WEB | eth0 | 10.0.50.10/24 | gw 10.0.50.1 |
| INET | eth0 | 203.0.113.2/30 | route `10.0.0.0/16 via 203.0.113.1` (lab shortcut instead of NAT) |

## 6. VLAN Table

Not applicable — each zone is a routed interface.

## 7. Configuration Files

| Device | File |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |

## 8. Implementation Steps

**Task 1 — Threat model and policy matrix (deliverable).** Before configuring, fill this matrix in your notes;
the final configuration must match it exactly.

| Source → Destination | Allowed | Action |
|---|---|---|
| INSIDE → OUTSIDE | HTTP, HTTPS, DNS, ICMP | inspect |
| OUTSIDE → DMZ | HTTPS to 10.0.50.10 | inspect |
| DMZ → OUTSIDE | HTTP, HTTPS, DNS (updates) | inspect |
| INSIDE → DMZ | HTTPS to 10.0.50.10, SSH from users | inspect |
| INSIDE → self | SSH | inspect |
| OUTSIDE → self | ICMP echo to 203.0.113.1 | pass |
| everything else | — | drop + log |

Also list which threats each layer addresses: anti-spoofing ACL (forged sources), ZBFW (unsolicited inbound,
lateral DMZ→INSIDE movement, half-open floods), self-zone policy (attacks on the router), logging (detection).

**Task 2 — Baseline.** Address everything (no zones yet), add the INET route, start nginx on SRV-WEB and INET.
Confirm that INET can reach PC1 (`ping 10.0.10.10`, `nc -zv 10.0.10.10 22`) — this is what the firewall must stop.

**Task 3 — Anti-spoofing first layer.** Apply `OUTSIDE-ANTISPOOF` inbound on Gi1. From INET,
`sudo hping3 -1 -a 10.0.10.99 -c 3 10.0.50.10` must hit line 10.

**Task 4 — Zones, class-maps and policy-maps.** Create the global and named parameter maps, the class-maps,
policy-maps, zones and zone-pairs from R1.cfg. Then assign the interfaces **in one maintenance step** — as soon as
one interface is a zone member, traffic between a zone member and a non-member is dropped:

```text
interface GigabitEthernet1
 zone-member security OUTSIDE
interface GigabitEthernet2
 zone-member security INSIDE
interface GigabitEthernet3
 zone-member security DMZ
```

**Task 5 — Test every zone pair.**

| Test | From | Command | Expected |
|---|---|---|---|
| Browse | PC1 | `curl -m5 http://203.0.113.2` | page |
| Return traffic only | INET | `nc -zv -w3 10.0.10.10 22` | timeout |
| Publish | INET | `curl -k -m5 https://10.0.50.10` | page |
| Not published | INET | `curl -m5 http://10.0.50.10` | timeout |
| No lateral move | SRV-WEB | `nc -zv -w3 10.0.10.10 22` | timeout (no DMZ→INSIDE pair) |
| Admin | PC1 | `ssh netadmin@10.0.10.1` | login |
| Router ping | INET | `ping -c3 203.0.113.1` | replies |
| Router SSH | INET | `nc -zv -w3 203.0.113.1 22` | timeout |

During a long `curl` run `show policy-map type inspect zone-pair ZP-IN-OUT sessions` and identify the session.

**Task 6 — Half-open limits under a SYN flood.** From INET: `sudo hping3 -S -p 443 -i u100 --rand-source 10.0.50.10`
is dropped by the anti-spoof ACL only for private sources; random public sources pass and create half-open
sessions. Watch `show policy-firewall stats zone-pair ZP-OUT-DMZ` (or `show platform hardware qfp active feature
firewall drop all`) and the log for half-open/max-incomplete messages. Then `curl -k https://10.0.50.10` from PC1
(INSIDE→DMZ) and note whether legitimate traffic still works.

**Task 7 — Audit trail and drop logs.** `show logging | include FW` — identify a session start/stop record from
`audit-trail on` and a `drop log` record. Write down the 5-tuple, zone-pair and class for one example of each.

**Task 8 — What a port-based firewall cannot see.** On INET run SSH on TCP 443: `sudo /usr/sbin/sshd -p 443 -D`
(stop nginx first). From PC1 `ssh -p 443 user@203.0.113.2` succeeds: `match protocol https` in ZBFW classifies by
port (PAM), so an SSH tunnel — or malware command-and-control — passes as "HTTPS". Confirm with
`show policy-map type inspect zone-pair ZP-IN-OUT sessions` (protocol shown as https).

**Task 9 — NGFW requirements table (deliverable).** For each capability write: does ZBFW provide it (yes/partial/no),
how you tested or why not, and what an NGFW does instead. Minimum rows: stateful inspection, application
identification independent of port, IPS signatures, URL/DNS category filtering, file/malware inspection and
retrospective verdicts, TLS decryption policy, user/identity-based rules, central management and threat
intelligence feeds. Lab 14-11 implements several rows with open-source tools.

## 9. Verification

| Command | What it proves |
|---|---|
| `show zone security` | Zones and member interfaces |
| `show zone-pair security` | Zone-pairs and attached policies |
| `show policy-map type inspect zone-pair` | Per-class packet counters, inspect/pass/drop |
| `show policy-map type inspect zone-pair ZP-IN-OUT sessions` | Active stateful sessions with protocol and 5-tuple |
| `show parameter-map type inspect INSPECT-PM` | Timeouts and half-open thresholds |
| `show ip access-lists OUTSIDE-ANTISPOOF` | Spoofed sources stopped before the firewall |
| `show logging \| include FW` | Audit-trail and dropped-packet records |

## 10. Expected Output

Representative output (format varies between IOS XE releases):

```text
R1# show zone-pair security
Zone-pair name ZP-IN-OUT 1
    Source-Zone INSIDE  Destination-Zone OUTSIDE
    service-policy PM-IN-TO-OUT
Zone-pair name ZP-OUT-DMZ 2
    Source-Zone OUTSIDE  Destination-Zone DMZ
    service-policy PM-OUT-TO-DMZ
...
```

```text
R1# show policy-map type inspect zone-pair ZP-IN-OUT sessions
 Zone-pair: ZP-IN-OUT
  Service-policy inspect : PM-IN-TO-OUT
    Class-map: CM-IN-TO-OUT (match-any)
      Match: protocol https
      Inspect
        Established Sessions
         Session ID 0x0000004C (10.0.10.10:51544)=>(203.0.113.2:443) https SIS_OPEN
          Created 00:00:41, Last heard 00:00:02
          Bytes sent (initiator:responder) [3921:5120]
    Class-map: class-default (match-any)
      Drop
        14 packets, 840 bytes
```

```text
%FW-6-SESS_AUDIT_TRAIL_START: (target:class)-(ZP-IN-OUT:CM-IN-TO-OUT):Start https session: initiator (10.0.10.10:51544) -- responder (203.0.113.2:443)
%FW-6-DROP_PKT: Dropping tcp pkt from GigabitEthernet1 203.0.113.2:40112 => 10.0.10.10:22 due to Zone-pair without policy
```

## 11. Troubleshooting Scenarios

**Fault A — Everything breaks after the first `zone-member` command**

- *Break it:* assign only Gi2 to INSIDE and leave Gi1 without a zone.
- *Symptoms:* PC1 loses all Internet access.
- *Diagnose:* `show zone security` — Gi1 is not a member; traffic between a member and a non-member is dropped.
- *Fix:* assign all interfaces (or none) during the change window.

**Fault B — Published web server unreachable**

- *Break it:* change `CM-OUT-TO-DMZ-WEB` to `match protocol http` while keeping the ACL for port 443 (match-all).
- *Symptoms:* `curl -k https://10.0.50.10` from INET times out; class-default drop counter rises on ZP-OUT-DMZ.
- *Diagnose:* `show policy-map type inspect zone-pair ZP-OUT-DMZ` — the class never matches because both conditions must be true.
- *Fix:* match-all needs consistent conditions (ACL port 443 + protocol https).

**Fault C — Router stops answering Internet pings after a "hardening" change**

- *Break it:* add `zone-pair security ZP-SELF-OUT source self destination OUTSIDE` with a policy whose only class inspects SSH (class-default drop).
- *Symptoms:* INET `ping 203.0.113.1` times out although ZP-OUT-SELF still passes echo requests; R1 also cannot ping INET.
- *Diagnose:* `show zone-pair security | include self`; `show policy-map type inspect zone-pair ZP-SELF-OUT` — echo replies counted in class-default drop. While no self→OUTSIDE pair existed, router-originated traffic was allowed implicitly; `pass` on ZP-OUT-SELF is stateless, so the reply needs its own permission.
- *Fix:* remove ZP-SELF-OUT or add a class that passes ICMP echo-reply and inspects router-originated traffic.

**Fault D — The SYN flood takes the web server down**

- *Break it:* remove `max-incomplete` and `one-minute` lines from INSPECT-PM and raise `tcp synwait-time` to 30.
- *Symptoms:* during Task 6 the half-open session count grows without limit and SRV-WEB's backlog fills.
- *Diagnose:* `show policy-map type inspect zone-pair ZP-OUT-DMZ sessions | count SIS_OPENING`.
- *Fix:* restore the thresholds; in production add an upstream DDoS service — a branch router is not a DDoS solution.

## 12. Final Solution

Inbound packets first pass OUTSIDE-ANTISPOOF, then the zone firewall: INSIDE may browse, DMZ may fetch updates,
the Internet may reach only HTTPS on 10.0.50.10, users may manage the DMZ server and the router over SSH, the
Internet may only ping the router, and every other flow is dropped and logged. INSPECT-PM sets short idle timers,
audit trails and half-open limits. The documented gap (port-based classification) leads to the NGFW requirements in
Lab 14-11. Config: [R1](configs/final/R1.cfg).

## 13. Lessons Learned

- Threat defense is layered: each control (anti-spoofing, stateful policy, self-zone protection, logging) covers different attacks.
- ZBFW denies by default between zones; plan the zone-pair matrix before touching interfaces.
- Stateful inspection allows return traffic without opening inbound rules; `pass` is stateless and needs a rule per direction.
- Port-based classification is not application identification — an NGFW adds app-ID, IPS, URL/DNS and malware controls, TLS inspection and identity.

> **ملاحظة:** الجدار الناري الحالي يصنّف الحركة حسب المنفذ فقط، لذلك يمرّ SSH عبر المنفذ 443 على أنه HTTPS؛ هذا هو الفرق الجوهري مع الجدار الناري من الجيل التالي (NGFW).

## 14. Cleanup and Reset

1. Remove zone membership from all interfaces in one step (`no zone-member security ...` on Gi1–Gi3), then remove zone-pairs, zones, policy-maps, class-maps and parameter-maps.
2. `no ip access-group OUTSIDE-ANTISPOOF in` on Gi1.
3. On INET stop the SSH daemon on port 443 and hping3; restart nginx if needed.
4. Full reset: `write erase` + `reload` without saving. GNS3: delete or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-09-zbfw-layered-threat-defense --replace`. CML: Stop → Wipe → Delete.
