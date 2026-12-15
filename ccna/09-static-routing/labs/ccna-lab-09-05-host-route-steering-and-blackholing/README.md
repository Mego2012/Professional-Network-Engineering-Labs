# Lab 09-05 — Host Routes for Traffic Steering, Management Reachability and Black-Holing

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-09-05-host-route-steering-and-blackholing` |
| Track / Module | CCNA — [09 Static Routing](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML (5 nodes: fits CML-Free); Packet Tracer partially |
| Requirements | 3 x Cisco IOSv 15.9 (CML licence or own images; CML-Free uses IOL); free Debian/Ubuntu containers — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 3.2.a, 3.3.b, 3.3.c |
| Validation status | Static review — not executed on an emulator; all output is representative |

## 1. Objective

- Design and configure IPv4 /32 and IPv6 /128 host routes that steer one application flow onto a different path than its subnet, in **both** directions.
- Use host routes for management loopbacks and for a health-probe target, and a Null0 host route to quarantine a single address.
- Prove every forwarding decision with longest-match evidence (`show ip route <address>`, `show ip cef`, traceroute from each end).
- Make a host route fail safely with IP SLA object tracking, so that a failure beyond the next hop does not create a black hole.
- Diagnose three host-route faults: a mistyped next hop that silently cancels the steering, a black hole behind a healthy next hop, and a forgotten quarantine route.

## 2. Scenario

The branch reaches the data-center server LAN over path A, a high-capacity but high-latency service. The payment
API (10.0.40.20) must use path B, a low-latency service that is billed per flow, and the provider of path B only
accepts the payment traffic. The payment terminal at the branch uses a dedicated address (10.1.10.50). Security has
also asked you to cut off a compromised server (10.0.40.66) from the branch immediately while the server team
investigates. Routing must stay static — the change board does not allow a routing protocol on path B.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Branch edge | Cisco IOSv 15.9 | ISR 4331 | 1 |
| R2 | Data-center router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| R3 | Path B transit (host routes only) | Cisco IOSv 15.9 | ISR 4331 | 1 |
| PC1 | Branch client and payment terminal | Debian/Ubuntu container | PC-PT (one address only) | 1 |
| SRV1 | Server LAN (three addresses) | Debian/Ubuntu container | Server-PT (one address only) | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 x3 — licensed Cisco images included with CML; CML-Free substitutes IOL. 5 nodes fit CML-Free.
- Linux containers (free): `apt install iproute2 iputils-ping traceroute curl`.
- Packet Tracer 8.x (free) supports host routes, Null0 and traceroute; it cannot give one PC several addresses, so use extra PCs on a switch, and IP SLA support depends on the router model.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.1.10.11 (users)<br/>10.1.10.50 (payment)"] -- "eth0 — Gi0/0<br/>10.1.10.0/24" --- R1["R1<br/>Lo0 10.1.0.1"]
    R1 -- "Gi0/1 .1 — .2 Gi0/1<br/>PATH A 10.255.12.0/30" --- R2["R2<br/>Lo0 10.0.0.2"]
    R1 -- "Gi0/2 .1 — .2 Gi0/1<br/>PATH B 10.255.13.0/30" --- R3["R3<br/>Lo0 10.0.0.3<br/>host routes only"]
    R3 -- "Gi0/2 .1 — .2 Gi0/2<br/>PATH B 10.255.23.0/30" --- R2
    R2 -- "Gi0/0 — eth0<br/>10.0.40.0/24" --- SRV1["SRV1<br/>10.0.40.10 (general)<br/>10.0.40.20 (payment API)<br/>10.0.40.66 (quarantined)"]
```

IPv6 follows the same plan: LANs 2001:db8:1:10::/64 and 2001:db8:0:40::/64, links 2001:db8:ffff:12/13/23::/64.

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Description |
|---|---|---|---|---|
| R1 | Gi0/0 | 10.1.10.1/24 | 2001:db8:1:10::1/64 | Branch LAN |
| R1 | Gi0/1 | 10.255.12.1/30 | 2001:db8:ffff:12::1/64 | Path A |
| R1 | Gi0/2 | 10.255.13.1/30 | 2001:db8:ffff:13::1/64 | Path B |
| R1 | Lo0 | 10.1.0.1/32 | — | Management |
| R2 | Gi0/0 | 10.0.40.1/24 | 2001:db8:0:40::1/64 | Server LAN |
| R2 | Gi0/1 | 10.255.12.2/30 | 2001:db8:ffff:12::2/64 | Path A |
| R2 | Gi0/2 | 10.255.23.2/30 | 2001:db8:ffff:23::2/64 | Path B |
| R2 | Lo0 | 10.0.0.2/32 | — | Management |
| R3 | Gi0/1 | 10.255.13.2/30 | 2001:db8:ffff:13::2/64 | Path B, branch side |
| R3 | Gi0/2 | 10.255.23.1/30 | 2001:db8:ffff:23::1/64 | Path B, DC side |
| R3 | Lo0 | 10.0.0.3/32 | — | Management |
| PC1 | eth0 | 10.1.10.11/24, 10.1.10.50/24 (gw .1) | 2001:db8:1:10::11, ::50 /64 | Users / payment terminal |
| SRV1 | eth0 | 10.0.40.10, .20, .66 /24 (gw .1) | 2001:db8:0:40::10, ::20, ::66 /64 | General / payment API / quarantined |

## 6. VLAN Table

Not applicable — all links are routed point-to-point or single-host segments; this lab has no Layer 2 segmentation.

## 7. Configuration Files

| Device | Initial | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) | [configs/final/R3.cfg](configs/final/R3.cfg) |

The initial state routes both LANs over path A with network routes only. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build and baseline**

Load the initial configs. Configure the hosts:

```bash
# PC1
sudo ip addr add 10.1.10.11/24 dev eth0 && sudo ip addr add 10.1.10.50/24 dev eth0
sudo ip route add default via 10.1.10.1
sudo ip -6 addr add 2001:db8:1:10::11/64 dev eth0 && sudo ip -6 addr add 2001:db8:1:10::50/64 dev eth0
sudo ip -6 route add default via 2001:db8:1:10::1
# SRV1
for a in 10 20 66; do sudo ip addr add 10.0.40.$a/24 dev eth0; sudo ip -6 addr add 2001:db8:0:40::$a/64 dev eth0; done
sudo ip route add default via 10.0.40.1 && sudo ip -6 route add default via 2001:db8:0:40::1
```

From PC1 `traceroute -n 10.0.40.20` — second hop 10.255.12.2 (path A). Everything works; nothing is steered yet.

**Task 2 — Design the host routes (deliverable)**

Before configuring, fill this table for R1, R2 and R3: *destination prefix | next hop | why this prefix length*.
It must cover the payment API in the forward direction, the payment client in the return direction, the three
management loopbacks, the quarantine and the IPv6 equivalents. Rule to apply: a host route only changes the path
of traffic whose **destination** is that address, so a symmetric steered flow needs a host route for the server on
the way out and a host route for the client on the way back — and every transit router on path B needs both.

**Task 3 — Forward steering on R1 and R3**

```text
R1(config)# ip route 10.0.40.20 255.255.255.255 10.255.13.2 name PAYMENT-API-PATH-B
R1(config)# ipv6 route 2001:db8:0:40::20/128 2001:db8:ffff:13::2
R3(config)# ip route 10.0.40.20 255.255.255.255 10.255.23.2 name PAYMENT-API
R3(config)# ipv6 route 2001:db8:0:40::20/128 2001:db8:ffff:23::2
```

Prove the longest match on R1:

```text
R1# show ip route 10.0.40.20
R1# show ip route 10.0.40.10
R1# show ip cef 10.0.40.20
```

10.0.40.20 matches the /32 via 10.255.13.2; 10.0.40.10 matches only the /24 via 10.255.12.2.

**Task 4 — Return steering on R2 and R3, and a traceroute from both ends**

```text
R2(config)# ip route 10.1.10.50 255.255.255.255 10.255.23.1 name PAYMENT-CLIENT-PATH-B
R2(config)# ipv6 route 2001:db8:1:10::50/128 2001:db8:ffff:23::1
R3(config)# ip route 10.1.10.50 255.255.255.255 10.255.13.1 name PAYMENT-CLIENT
R3(config)# ipv6 route 2001:db8:1:10::50/128 2001:db8:ffff:13::1
```

Test all four combinations and record the paths:

```bash
traceroute -n -s 10.1.10.50 10.0.40.20     # PC1, payment flow: path B
traceroute -n -s 10.1.10.11 10.0.40.20     # PC1, user to payment API: B out, A back (asymmetric)
traceroute -n -s 10.0.40.20 10.1.10.50     # SRV1, payment reply direction: path B
traceroute -n -s 10.0.40.10 10.1.10.11     # SRV1, general traffic: path A
traceroute -6 -n -s 2001:db8:1:10::50 2001:db8:0:40::20
curl -s -o /dev/null -w '%{time_connect}\n' --interface 10.1.10.50 http://10.0.40.20/   # if a web service runs on SRV1
```

Explain in two sentences why the second test is asymmetric and why that matters for stateful firewalls.

**Task 5 — Host routes for management**

```text
R1(config)# ip route 10.0.0.2 255.255.255.255 10.255.12.2 name R2-LOOPBACK
R1(config)# ip route 10.0.0.3 255.255.255.255 10.255.13.2 name R3-LOOPBACK
R2(config)# ip route 10.1.0.1 255.255.255.255 10.255.12.1 name R1-LOOPBACK
```

From R1: `ping 10.0.0.2 source Loopback0` and `ping 10.0.0.3`. R3 has no route back to 10.1.0.1, so the first
succeeds and `ping 10.0.0.3 source Loopback0` fails while `ping 10.0.0.3` (sourced from Gi0/2, connected to R3)
works. Decide whether R3 needs `ip route 10.1.0.1 255.255.255.255 10.255.13.1` and justify the answer.

**Task 6 — Quarantine with a Null0 host route**

```text
R1(config)# ip route 10.0.40.66 255.255.255.255 Null0 name QUARANTINE-INC0815
R1(config)# ipv6 route 2001:db8:0:40::66/128 Null0
```

From PC1, `ping 10.0.40.66` and `traceroute -n 10.0.40.66`: R1 answers with ICMP *host unreachable* (`!H`).
Now hide the router's answer, which is the usual production choice:

```text
R1(config)# interface Null0
R1(config-if)# no ip unreachables
```

Repeat: the probes now simply time out. `show ip route 10.0.40.66` shows `directly connected, via Null0`.
10.0.40.10 and 10.0.40.20 on the same server are still reachable — a host route isolates exactly one address.

**Task 7 — Make the steering fail safely**

Shut path B behind R3 (`R3(config)# interface Gi0/2` → `shutdown`). R1's next hop 10.255.13.2 is still up, so
the /32 stays installed and payment traffic is black-holed at R3 (Fault B). Fix it on R1 and R2 with tracking,
including a host route that sends the probe through R3:

```text
R1(config)# ip route 10.255.23.2 255.255.255.255 10.255.13.2 name SLA-TARGET-VIA-B
R1(config)# ip sla 1
R1(config-ip-sla)# icmp-echo 10.255.23.2 source-ip 10.255.13.1
R1(config-ip-sla-echo)# frequency 5
R1(config)# ip sla schedule 1 life forever start-time now
R1(config)# track 1 ip sla 1 reachability
R1(config)# no ip route 10.0.40.20 255.255.255.255 10.255.13.2
R1(config)# ip route 10.0.40.20 255.255.255.255 10.255.13.2 track 1 name PAYMENT-API-PATH-B
```

On R2 mirror it (probe 10.255.13.1 from 10.255.23.2 with `ip route 10.255.13.1 255.255.255.255 10.255.23.1`,
and the tracked `ip route 10.1.10.50 255.255.255.255 10.255.23.1 track 1`). Repeat the failure: the tracked
routes disappear and longest match falls back to the /24 network routes over path A. The IPv6 host routes are
not tracked in this design — record that limitation in your design table.

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `show ip route 10.0.40.20` / `10.0.40.10` | R1 | /32 via path B wins for the API; the /24 via path A for every other server |
| `show ip cef 10.0.40.20` | R1 | The forwarding table uses the /32 next hop 10.255.13.2 |
| `show ip route static` | R1, R2, R3 | All host routes present with their names; R3 has host routes only |
| `traceroute -n -s 10.1.10.50 10.0.40.20` | PC1 | Payment flow on path B forward |
| `traceroute -n -s 10.0.40.20 10.1.10.50` | SRV1 | Payment flow on path B in return |
| `show ipv6 route 2001:db8:0:40::20` | R1 | IPv6 /128 host route via path B |
| `show ip route 10.0.40.66` | R1 | Quarantine host route to Null0 |
| `show track 1` / `show ip sla statistics 1` | R1, R2 | Path B health; state Up, return code OK |
| `show ip route 10.0.40.20` after R3 Gi0/2 shut | R1 | Falls back to the /24 via 10.255.12.2 |

## 10. Expected Output

Representative output.

```text
R1# show ip route 10.0.40.20
Routing entry for 10.0.40.20/32
  Known via "static", distance 1, metric 0
  Routing Descriptor Blocks:
  * 10.255.13.2
      Route metric is 0, traffic share count is 1

R1# show ip route 10.0.40.10
Routing entry for 10.0.40.0/24
  Known via "static", distance 1, metric 0
  Routing Descriptor Blocks:
  * 10.255.12.2
      Route metric is 0, traffic share count is 1

R1# show ip route 10.0.40.66
Routing entry for 10.0.40.66/32
  Known via "static", distance 1, metric 0 (connected)
  Routing Descriptor Blocks:
  * directly connected, via Null0
      Route metric is 0, traffic share count is 1
```

```text
PC1$ traceroute -n -s 10.1.10.50 10.0.40.20
traceroute to 10.0.40.20 (10.0.40.20), 30 hops max, 60 byte packets
 1  10.1.10.1   1.102 ms  0.988 ms  0.951 ms
 2  10.255.13.2  2.310 ms  2.204 ms  2.187 ms
 3  10.255.23.2  3.415 ms  3.322 ms  3.300 ms
 4  10.0.40.20  4.102 ms  4.010 ms  3.987 ms

PC1$ traceroute -n 10.0.40.66          # before "no ip unreachables"
 1  10.1.10.1  1.010 ms !H  0.944 ms !H  0.921 ms !H
```

```text
R1# show track 1
Track 1
  IP SLA 1 reachability
  Reachability is Up
    2 changes, last change 00:00:41
  Latest operation return code: OK
  Latest RTT (millisecs) 3
  Tracked by:
    Static IP Routing 0
```

## 11. Troubleshooting Scenarios

**Fault A — Mistyped next hop silently cancels the steering**

- *Break it:* on R1 replace the payment host route with `ip route 10.0.40.20 255.255.255.255 10.255.31.2` (digits swapped).
- *Symptoms:* no outage at all — the payment API still answers, but over path A with higher latency; the path B provider reports zero payment traffic.
- *Diagnose:* `show ip route 10.0.40.20` returns the /24 entry via 10.255.12.2; `show running-config | include 10.0.40.20` shows the host route is configured; `show ip route 10.255.31.2` → `% Network not in table`, so the recursive next hop cannot be resolved and the /32 is not installed (`show ip static route`, where supported, lists it as inactive).
- *Root cause:* a static route whose next hop is unreachable is silently left out of the routing table, and longest match falls back to the less specific route — the steering intent is lost without any error.
- *Fix:* correct next hop 10.255.13.2.

**Fault B — Black hole behind a healthy next hop**

- *Break it:* remove `track 1` from the host routes on R1 and R2, then shut R3 Gi0/2.
- *Symptoms:* `traceroute -s 10.1.10.50 10.0.40.20` stops at 10.255.13.2; general traffic is fine.
- *Diagnose:* `show ip route 10.0.40.20` on R1 still points to 10.255.13.2 (the next hop is reachable); on R3 `show ip route 10.0.40.20` → the route via 10.255.23.2 is gone.
- *Root cause:* a static route only checks that its next hop is resolvable, not that the path beyond it works.
- *Fix:* restore the tracked routes (Task 7); in production consider a routing protocol on path B.

**Fault C — Forgotten quarantine**

- *Break it:* leave the Null0 route in place after the incident is closed and the server team reuses 10.0.40.66 for a new print server.
- *Symptoms:* branch users cannot print; SRV1 and R2 can reach 10.0.40.66; with `no ip unreachables` on Null0 there is not even an error message.
- *Diagnose:* `show ip route 10.0.40.66` on R1 → `via Null0`; `show ip route static | include Null0`; the route name `QUARANTINE-INC0815` points to the incident.
- *Root cause:* a /32 beats the /24 forever unless someone removes it.
- *Fix:* `no ip route 10.0.40.66 255.255.255.255 Null0` and the IPv6 equivalent; name every quarantine route after its ticket and review them at incident closure.

## 12. Final Solution

R1 sends the server LAN over path A with network routes and the payment API (IPv4 /32, IPv6 /128) over path B with
host routes; R2 does the same for the return traffic to the payment client; R3 knows only those host routes. IP SLA
probes across path B on R1 and R2 withdraw the IPv4 host routes when path B fails, so longest match falls back to
path A. Management loopbacks and the probe target are reached with host routes, and a named Null0 host route
quarantines 10.0.40.66 silently. Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg).

## 13. Lessons Learned

- A host route (/32 or /128) is the most specific route possible: it always wins over network and default routes, whatever their AD.
- Host routes steer by destination only; symmetric steering needs a host route for each end of the flow on every router along the path.
- A transit router can carry only host routes, which keeps a special-purpose path from carrying anything else.
- Null0 host routes are a fast, precise quarantine tool; name them and remove them when the incident closes.
- Static routes do not see failures beyond the next hop; track them or use a routing protocol.

> **ملاحظة:** المسار المضيف (/32 أو /128) هو أدق مسار ممكن، فيتغلب دائماً على مسار الشبكة الأقل تحديداً بغض النظر عن المسافة الإدارية.

### References

- Cisco — IP Routing: Static Routing Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_static/configuration/15-mt/irs-15-mt-book.html>
- Cisco — IP SLAs Configuration Guide (object tracking): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipsla/configuration/15-mt/sla-15-mt-book.html>

## 14. Cleanup and Reset

1. **Restore interfaces:** `no shutdown` on R3 Gi0/2 and any interface you shut.
2. **Undo faults** from section 11.
3. **Reset the routers:** `write erase` and `reload` (answer `no` to *Save?*), then paste [configs/initial](configs/initial/).
   IP SLA operations and tracks are removed with the configuration.
4. **Reset the hosts:** `sudo ip addr flush dev eth0` and `sudo ip -6 addr flush dev eth0 scope global`, or restart the containers.
5. **Emulator project.** GNS3: delete the project or rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs --configs initial`.
   CML: stop, wipe and delete the lab.
