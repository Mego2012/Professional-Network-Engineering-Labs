# Lab 04-03 — Dual-Stack Troubleshooting: Prefix, Gateway and Router Advertisement Faults

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-04-03-dual-stack-troubleshooting` |
| Track / Module | CCNA — [04 IPv4 and IPv6 Addressing](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML (6 nodes: above CML-Free) |
| Requirements | 2 x Cisco IOSv 15.9 + 1 x IOSvL2 15.2 (CML licence or own images) or free Packet Tracer; free VPCS and Linux hosts — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.6, 1.8, 1.9, 1.10, 3.3 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Troubleshoot IPv4 and IPv6 **independently** on the same network and explain why one stack can work while the other fails.
- Read a host's IPv6 state (link-local only, SLAAC address, default router learned from RA) and map each missing item to a router-side cause.
- Identify six faults pre-loaded in `configs/initial` and the host settings: IPv6 routing disabled, a non-/64 prefix that prevents SLAAC, suppressed RAs, a wrong IPv6 next hop, a missing IPv4 default route and a wrong host gateway.
- Use ICMPv6 Neighbor Discovery evidence (`show ipv6 interface`, `show ipv6 neighbors`, `show ipv6 routers`) as a diagnostic tool.

## 2. Scenario

The dual-stack network of Lab 04-01 was rebuilt by a junior engineer from memory after a
hardware swap. The service desk reports:

| Ticket | Report |
|---|---|
| T1 | "HQ PCs show only an `fe80::` IPv6 address." |
| T2 | "PC2 at HQ cannot reach anything outside its subnet over IPv4; PC1 next to it can." |
| T3 | "Branch PC3 has no IPv6 global address at all." |
| T4 | "Branch PC3 cannot reach HQ over IPv4; ping to its own gateway works." |
| T5 | "After someone fixed IPv6 addressing at the branch, PC3 still cannot reach HQ over IPv6." |

Applications use IPv6 first when a name has an AAAA record (Happy Eyeballs falls back to IPv4
after a short delay), so users experience the IPv6 faults as "slow" rather than "broken" — a
classic dual-stack trap.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | HQ router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| R2 | Branch router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| SW1 | HQ access switch | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| PC1, PC3 | Hosts | VPCS (`ip auto` for SLAAC) | PC-PT | 2 |
| PC2 | Host with full IPv6 visibility | Debian/Ubuntu container | PC-PT | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 (2) and IOSvL2 15.2 (1) — licensed Cisco images, included with CML; CML-Free substitutes IOL/IOL-L2. Free alternative: Packet Tracer 8.x.
- VPCS and a Linux container — free.
- **6 nodes:** above the CML-Free limit of 5. On CML-Free remove PC1 (PC2 covers the HQ LAN).

> **Packet Tracer mapping:** ISR 4331 `Gi0/0/0` = Gi0/0, `Gi0/0/1` = Gi0/1; 2960 uplink `Gi0/1`, hosts
> `Fa0/1`, `Fa0/2`. PT PCs show *IPv6 Configuration → Automatic* results in the Desktop IP
> configuration window; `ipconfig /all` in the PT command prompt shows the IPv6 default gateway.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1 (VPCS)<br/>10.0.10.11/24<br/>SLAAC"] -- "Gi0/1" --- SW1["SW1<br/>VLAN 10<br/>10.0.10.2"]
    PC2["PC2 (Linux)<br/>10.0.10.12/24<br/>SLAAC"] -- "Gi0/2" --- SW1
    SW1 -- "Gi0/0 — Gi0/0<br/>10.0.10.0/24<br/>2001:db8:0:10::/64" --- R1["R1<br/>Lo0 10.0.0.1<br/>2001:db8::1"]
    R1 -- "Gi0/1 — 10.255.1.0/30<br/>2001:db8:ffff:1::/64 — Gi0/1" --- R2["R2<br/>Lo0 10.1.0.1<br/>2001:db8::2"]
    R2 -- "Gi0/0 — 10.1.10.0/24<br/>2001:db8:1:10::/64" --- PC3["PC3 (VPCS)<br/>10.1.10.13/24<br/>SLAAC"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Link-local | Description |
|---|---|---|---|---|---|
| R1 | Gi0/0 | 10.0.10.1/24 | 2001:db8:0:10::1/64 | fe80::1 | HQ LAN |
| R1 | Gi0/1 | 10.255.1.1/30 | 2001:db8:ffff:1::1/64 | fe80::1 | To R2 |
| R1 | Lo0 | 10.0.0.1/32 | 2001:db8::1/128 | — | Router ID |
| R2 | Gi0/0 | 10.1.10.1/24 | 2001:db8:1:10::1/64 | fe80::1 | Branch LAN |
| R2 | Gi0/1 | 10.255.1.2/30 | 2001:db8:ffff:1::2/64 | fe80::2 | To R1 |
| R2 | Lo0 | 10.1.0.1/32 | 2001:db8::2/128 | — | Router ID |
| SW1 | Vlan10 | 10.0.10.2/24 | — | — | Switch management (gateway 10.0.10.1) |
| PC1 | eth0 | 10.0.10.11/24, gw 10.0.10.1 | SLAAC 2001:db8:0:10::/64 | EUI-64 | HQ |
| PC2 | eth0 | 10.0.10.12/24, gw 10.0.10.1 | SLAAC 2001:db8:0:10::/64 | EUI-64 / random | HQ |
| PC3 | eth0 | 10.1.10.13/24, gw 10.1.10.1 | SLAAC 2001:db8:1:10::/64 | EUI-64 | Branch |

### Initial host settings (enter exactly these at the start — they contain one fault)

```text
PC1> ip 10.0.10.11/24 10.0.10.1
PC1> ip auto
PC3> ip 10.1.10.13/24 10.1.10.1
PC3> ip auto
```

```bash
# PC2 (Linux)
sudo ip address add 10.0.10.12/24 dev eth0
sudo ip route add default via 10.0.10.254
sudo sysctl -w net.ipv6.conf.eth0.accept_ra=1
```

## 6. VLAN Table

| VLAN | Name | Subnet | Ports | Notes |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24, 2001:db8:0:10::/64 | SW1 Gi0/0–2 | Router uplink is an access port |

## 7. Configuration Files

| Device | Initial (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Build with `--configs initial`, configure the hosts as above, and diagnose from `show` commands
before opening the initial configs.

## 8. Implementation Steps

**Task 1 — Build the symptom matrix.** For each host and each stack, test: own gateway, the
other LAN, the remote router loopback.

| From | IPv4 gateway | IPv4 remote (other LAN) | IPv6 address? | IPv6 gateway (fe80::1) | IPv6 remote |
|---|---|---|---|---|---|
| PC1 | | | | | |
| PC2 | | | | | |
| PC3 | | | | | |

VPCS: `show ip`, `show ipv6`, `ping <address>` (VPCS recognises IPv6 addresses). Linux:
`ip -4 route`, `ip -6 address`, `ip -6 route`, `ping -6`.

**Task 2 — Split the problem per stack.** IPv4 and IPv6 share only Layers 1 and 2. If one stack
works between two hosts, cabling, VLANs and switching are proven; concentrate on Layer 3 of the
other stack.

**Task 3 — IPv6 host state checklist (per LAN).**

| Host shows | Likely cause on the router |
|---|---|
| Only fe80:: address, no default router | No RAs: `ipv6 unicast-routing` missing, or `ipv6 nd ra suppress` |
| fe80:: address, default router present, no GUA | RA prefix not usable for SLAAC (length ≠ 64, A flag off) |
| GUA and default router, remote unreachable | Routing: missing/wrong static route or return route |

Router commands: `show ipv6 interface Gi0/0` (look for *ND router advertisements are sent every…*
or *are suppressed* and the prefix length), `show running-config | include unicast-routing`,
`show ipv6 route`, `show ipv6 neighbors`. Linux: `ip -6 route show default` lists the router(s)
learned from RAs; `rdisc6 eth0` (ndisc6 package) solicits and prints an RA.

**Task 4 — IPv4 checklist.** Host mask and gateway (`show ip` / `ip -4 route`), router interface
addresses, routes in **both** directions (`show ip route`), then `traceroute`.

**Task 5 — Fix one fault at a time** and update the matrix after each fix. Record symptom → evidence
→ root cause → fix.

## 9. Verification

| Command | What it proves |
|---|---|
| R1 `show ipv6 interface Gi0/0` | Global 2001:DB8:0:10::1, subnet 2001:DB8:0:10::/64, RAs sent |
| R2 `show ipv6 interface Gi0/0` | RAs sent (no *suppressed*) |
| R1/R2 `show ipv6 route static` | Branch /48 via 2001:db8:ffff:1::2; R2 default via 2001:db8:ffff:1::1 |
| R2 `show ip route static` | `0.0.0.0/0 via 10.255.1.1` |
| PC1/PC3 `show ipv6` | GUA in the correct /64, router link-local fe80::1 |
| PC2 `ip -4 route` / `ip -6 route` | Default via 10.0.10.1 and via fe80::1 dev eth0 |
| PC3 `ping 10.0.10.12` and `ping <PC2 IPv6 GUA>` | Both stacks end to end |
| R2 `ping 2001:DB8::1 source Loopback0` | Loopback-to-loopback IPv6 |

## 10. Expected Output

Representative output in the **initial** state:

```text
R1# show ipv6 interface GigabitEthernet0/0
GigabitEthernet0/0 is up, line protocol is up
  IPv6 is enabled, link-local address is FE80::1
  No Virtual link-local address(es):
  Global unicast address(es):
    2001:DB8:0:10::1, subnet is 2001:DB8:0:10::/60
  ...
  ND advertised reachable time is 0 (unspecified)
  ND router advertisements are sent every 200 seconds
```

(While `ipv6 unicast-routing` is missing, the ND lines about router advertisements are absent
because the device behaves as an IPv6 host.)

```text
PC2$ ip -6 route show
fe80::/64 dev eth0 proto kernel metric 256 pref medium
2001:db8:0:10::/60 dev eth0 proto ra metric 100 pref medium
default via fe80::1 dev eth0 proto ra metric 1024 expires 1789sec hoplimit 64 pref medium
```

PC2 learned an on-link /60 and a default router from the RA, but has no global address — SLAAC
only works with a /64 prefix.

Representative output after all fixes:

```text
PC3> show ipv6

NAME              : PC3[1]
LINK-LOCAL SCOPE  : fe80::250:79ff:fe66:6803/64
GLOBAL SCOPE      : 2001:db8:1:10:250:79ff:fe66:6803/64
DNS               :
ROUTER LINK-LAYER : 00:50:79:66:68:01
MAC               : 00:50:79:66:68:03
```

```text
R2# show ipv6 route static
S   ::/0 [1/0]
     via 2001:DB8:FFFF:1::1
```

## 11. Troubleshooting Scenarios

Six faults are present at the start. Diagnose them yourself before reading.

**F1 — IPv6 routing disabled on R1 (T1)**

- *Symptoms:* HQ hosts have only link-local addresses; no default router in `ip -6 route`.
- *Diagnose:* `show running-config | include unicast-routing` is empty; `show ipv6 interface Gi0/0`
  shows no RA timers; `debug ipv6 nd` shows no RAs being sent.
- *Root cause:* without `ipv6 unicast-routing` IOS acts as an IPv6 host: no RAs, no forwarding.
- *Fix:* `ipv6 unicast-routing`. This uncovers F2.

**F2 — Prefix length /60 on the HQ LAN (T1, continued)**

- *Symptoms:* after F1, hosts learn a default router and an on-link prefix but still no GUA.
- *Diagnose:* `show ipv6 interface Gi0/0` → *subnet is 2001:DB8:0:10::/60*; PC2 `ip -6 route` shows the /60.
- *Root cause:* SLAAC builds a 64-bit interface identifier, so it only works with /64 prefixes.
- *Fix:* `no ipv6 address 2001:DB8:0:10::1/60`, then `ipv6 address 2001:DB8:0:10::1/64`.

**F3 — RAs suppressed on R2 (T3)**

- *Symptoms:* PC3 has only a link-local address.
- *Diagnose:* `show ipv6 interface Gi0/0` on R2 → *ND RAs are suppressed (all)*. IPv6 routing is enabled,
  so this is an interface-level setting.
- *Root cause:* `ipv6 nd ra suppress all` (sometimes copied from a template for server or transit links).
- *Fix:* `no ipv6 nd ra suppress all`.

**F4 — IPv6 default route to a non-existent next hop on R2 (T5)**

- *Symptoms:* after F3, PC3 has a GUA and reaches fe80::1, but not HQ over IPv6.
- *Diagnose:* `show ipv6 route ::/0` — via 2001:DB8:FFFF:1::3; `ping 2001:DB8:FFFF:1::3` fails;
  `show ipv6 neighbors` shows the entry stuck in INCMP. A recursive static route is installed as long
  as its next hop *matches a connected prefix*, even if no device owns that address.
- *Fix:* `no ipv6 route ::/0 2001:DB8:FFFF:1::3`, then `ipv6 route ::/0 2001:DB8:FFFF:1::1`.

**F5 — IPv4 default route missing on R2 (T4)**

- *Symptoms:* PC3 pings 10.1.10.1 but not 10.0.10.x; meanwhile IPv6 (after F4) works — proof that
  Layers 1–2 are fine.
- *Diagnose:* `show ip route` on R2 — *Gateway of last resort is not set*; R1 has a route to 10.1.0.0/16,
  so the failure is on the return/forward path at R2 only.
- *Fix:* `ip route 0.0.0.0 0.0.0.0 10.255.1.1`.

**F6 — Wrong IPv4 gateway on PC2 (T2)**

- *Symptoms:* PC1 reaches the branch over IPv4, PC2 on the same switch does not.
- *Diagnose:* `ip -4 route` on PC2 — default via 10.0.10.254; `ip neigh` shows 10.0.10.254 FAILED.
  Compare with PC1's `show ip`.
- *Root cause:* host configuration error (in production: a wrong DHCP option 3 or a stale static setting).
- *Fix:* `sudo ip route replace default via 10.0.10.1`.

## 12. Final Solution

R1 has `ipv6 unicast-routing` and a /64 on its LAN; R2 sends RAs on its LAN and has correct IPv4
and IPv6 default routes toward R1; PC2 uses 10.0.10.1 as its IPv4 gateway. Every host has an IPv4
address, a SLAAC GUA and fe80::1 as its IPv6 default router, and both stacks work end to end.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [SW1](configs/final/SW1.cfg).

| Fault | Where | Fix |
|---|---|---|
| F1 | R1 global | `ipv6 unicast-routing` |
| F2 | R1 Gi0/0 | prefix /64 instead of /60 |
| F3 | R2 Gi0/0 | `no ipv6 nd ra suppress all` |
| F4 | R2 | `ipv6 route ::/0 2001:DB8:FFFF:1::1` |
| F5 | R2 | `ip route 0.0.0.0 0.0.0.0 10.255.1.1` |
| F6 | PC2 | default gateway 10.0.10.1 |

## 13. Lessons Learned

- Dual stack means two independent Layer 3 networks on shared Layers 1–2: test and fix each stack separately, and use the working one to prove the lower layers.
- In IPv6 the host's state tells you where to look: no RA (routing off or suppressed) → bad prefix (not /64, A flag) → routing.
- IPv6 hosts get their default gateway only from RAs; a missing RA breaks off-link traffic even when addresses are configured statically.
- Recursive static routes do not verify that the next hop exists; always ping the next hop after configuring one.
- Because clients prefer IPv6, a broken IPv6 path often shows up as slowness, not failure — monitor both stacks.

### References

- RFC 4861 — Neighbor Discovery for IPv6: <https://www.rfc-editor.org/rfc/rfc4861>
- RFC 4862 — IPv6 Stateless Address Autoconfiguration: <https://www.rfc-editor.org/rfc/rfc4862>
- RFC 8305 — Happy Eyeballs Version 2: <https://www.rfc-editor.org/rfc/rfc8305>

## 14. Cleanup and Reset

1. **Save your symptom matrix and fault log.**
2. **Return to the faulty starting point:** on R1, R2 and SW1 run `write erase` and `reload` (answer `no`
   to *Save?*), then paste [configs/initial](configs/initial/). On SW1 also `delete flash:vlan.dat` so
   VLAN 10 is re-created from the config.
3. **Reset the hosts.** VPCS: `clear ip`, `clear ipv6` and restart; Linux PC2:
   `sudo ip address flush dev eth0`, `sudo ip -6 address flush dev eth0 scope global` and
   `sudo ip route flush default` (or restart the container), then re-enter the initial host settings.
4. **Or rebuild in one step** in GNS3:
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --start --push-configs --configs initial`,
   or *Delete* the project in `python3 tools/gns3_launcher.py`. CML: stop, wipe and delete the lab.
   Packet Tracer: close without saving.
