# Lab 01-03 — Diagnosing a Mis-Cabled and Mis-Addressed Office Network

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-01-03-office-fault-diagnosis` |
| Track / Module | CCNA — [01 Network Fundamentals](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML (7 nodes: above CML-Free) |
| Requirements | 2 x Cisco IOSv 15.9 + 2 x IOSvL2 15.2 (CML licence or own images) or free Packet Tracer; free VPCS hosts — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.1, 1.4, 1.6, 1.10, 2.3 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Diagnose an unfamiliar network from user symptoms, without trusting the documentation, using CDP/LLDP, interface state and host IP parameters.
- Find a cabling error by comparing CDP/LLDP neighbours with the documented port map.
- Recognise the symptoms of a wrong subnet mask on the gateway, a duplicate IP address and a default route with an unreachable next hop.
- Decide, for each fault, whether to change the network or the documentation, and justify the choice.
- Deliver a corrected diagram, port map and IP plan together with a short fault report.

## 2. Scenario

A contractor installed the network for a ten-person office and left the documentation below.
Since go-live, users complain:

| User | Complaint |
|---|---|
| PC1 (front desk) | "Internet never worked. Printing to colleagues is fine." |
| PC2 (front desk) | "My connection drops for a few seconds every now and then." |
| PC3 (back office) | "I have no network at all." |
| Owner | "The contractor says everything is configured exactly as documented." |

**Documentation handed over by the contractor:**

```mermaid
flowchart LR
    PC1["PC1 .11"] -- "Gi0/1" --- SW1["SW1 .2"]
    PC2["PC2 .12"] -- "Gi0/2" --- SW1
    SW1 -- "Gi0/3 — Gi0/0" --- SW2["SW2 .3"]
    SW2 -- "Gi0/1" --- PC3["PC3 .150"]
    SW1 -- "Gi0/0 — Gi0/0" --- R1["R1 .1/24"]
    R1 -- "Gi0/1 — Gi0/0<br/>203.0.113.0/30" --- ISP["ISP"]
```

| Item | Documented value |
|---|---|
| LAN | 192.168.30.0/24, gateway 192.168.30.1 |
| SW1 / SW2 management | 192.168.30.2 / 192.168.30.3 |
| Hosts | PC1 .11, PC2 .12, PC3 .150 |
| WAN | 203.0.113.0/30, ISP .1, R1 .2; default route to the ISP |

You may change any device configuration. You may **not** visit the office — so re-cabling is
not an option today (it would be a site visit next week).

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Office router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| ISP | Simulated provider | Cisco IOSv 15.9 | ISR 4331 | 1 |
| SW1, SW2 | Office switches | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 2 |
| PC1, PC2, PC3 | Staff PCs | VPCS | PC-PT | 3 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 (2) and IOSvL2 15.2 (2) — licensed Cisco images, included with CML; CML-Free substitutes IOL/IOL-L2. Free alternative: Packet Tracer 8.x.
- VPCS — free.
- **7 nodes:** above the CML-Free limit of 5. On CML-Free omit PC1 and the ISP router (F4 is then diagnosed from `show ip route` only), or use GNS3/EVE-NG/Packet Tracer.

> **Building the lab:** the `lab.yaml` cables SW1 **Gi1/0** to SW2 Gi0/0 — that is the "real" cabling and
> part of the exercise; do not "correct" the cable in the emulator. In Packet Tracer cable SW1 `Fa0/24` to
> SW2 and leave the documented port (`Fa0/23`) configured as uplink. ISR 4331 interfaces are `Gi0/0/0`/`Gi0/0/1`.

## 4. Topology

Actual topology (as cabled, discovered with CDP/LLDP during the lab):

```mermaid
flowchart LR
    PC1["PC1<br/>192.168.30.11"] -- "Gi0/1" --- SW1["SW1<br/>mgmt 192.168.30.2"]
    PC2["PC2<br/>192.168.30.12"] -- "Gi0/2" --- SW1
    SW1 -- "Gi1/0 — Gi0/0" --- SW2["SW2<br/>mgmt 192.168.30.3"]
    SW2 -- "Gi0/1" --- PC3["PC3<br/>192.168.30.150"]
    SW1 -- "Gi0/0 — Gi0/0<br/>192.168.30.0/24" --- R1["R1<br/>192.168.30.1/24"]
    R1 -- "Gi0/1 .2 — Gi0/0 .1<br/>203.0.113.0/30" --- ISP["ISP<br/>Lo0 198.51.100.1"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address (final) | As found | Default gateway | Description |
|---|---|---|---|---|---|
| R1 | Gi0/0 | 192.168.30.1/24 | 192.168.30.1/**25** | — | LAN gateway |
| R1 | Gi0/1 | 203.0.113.2/30 | same | default route **203.0.113.1** (found: 203.0.113.5) | WAN |
| ISP | Gi0/0 | 203.0.113.1/30 | same | — | Hand-off |
| ISP | Lo0 | 198.51.100.1/32 | same | — | Internet test server |
| SW1 | Vlan1 | 192.168.30.2/24 | **192.168.30.12** | 192.168.30.1 | Management |
| SW2 | Vlan1 | 192.168.30.3/24 | same | 192.168.30.1 | Management |
| PC1 | eth0 | 192.168.30.11/24 | same | 192.168.30.1 | Front desk |
| PC2 | eth0 | 192.168.30.12/24 | same | 192.168.30.1 | Front desk |
| PC3 | eth0 | 192.168.30.150/24 | same | 192.168.30.1 | Back office |

Host settings (correct, enter them at the start): VPCS `ip 192.168.30.11/24 192.168.30.1` (PC1),
`ip 192.168.30.12/24 192.168.30.1` (PC2), `ip 192.168.30.150/24 192.168.30.1` (PC3).

## 6. VLAN Table

| VLAN | Name | Subnet | Ports | Notes |
|---|---|---|---|---|
| 1 | default | 192.168.30.0/24 | all used ports on SW1 and SW2 | Single flat LAN (segmentation is a later module) |

## 7. Configuration Files

| Device | Initial (as found) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| ISP | [configs/initial/ISP.cfg](configs/initial/ISP.cfg) | [configs/final/ISP.cfg](configs/final/ISP.cfg) |
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| SW2 | [configs/initial/SW2.cfg](configs/initial/SW2.cfg) | [configs/final/SW2.cfg](configs/final/SW2.cfg) |

Build with `--configs initial`. Work from symptoms and `show` output before opening the configs.

## 8. Implementation Steps

**Task 1 — Reproduce each complaint.** From each PC: `show ip`, ping the gateway, ping the other
PCs, ping 198.51.100.1. Fill in a matrix (rows: PC1–PC3; columns: gateway, PC1, PC2, PC3, SW1,
SW2, Internet).

**Task 2 — Discover the real topology.** On every device:

```text
show cdp neighbors
show lldp neighbors
show interfaces status            ! switches
show ip interface brief
```

Draw what you find and compare it with the contractor's diagram port by port. A configured-up
port with *notconnect* and a cabled port that is *disabled* are the signature of a cable in the
wrong port.

**Task 3 — Check every address and mask against the plan.**

```text
R1# show ip interface GigabitEthernet0/0 | include Internet
R1# show ip route connected
SW1# show ip interface brief | include Vlan
```

Calculate the range each mask defines. Which hosts fall outside R1's connected network?

**Task 4 — Look for duplicate addresses.**

```text
R1# show ip arp
R1# clear arp-cache
R1# show ip arp 192.168.30.12        ! repeat several times: does the MAC change?
SW1# show logging | include DUPADDR
```

Map each MAC to a port with `show mac address-table address <mac>` on the switches.

**Task 5 — Check the path to the Internet.**

```text
R1# show ip route
R1# show ip route static
R1# ping 203.0.113.1
R1# traceroute 198.51.100.1
```

**Task 6 — Fix and document.** For each fault decide *network change* or *documentation change*,
apply it, re-run the matrix from Task 1, and update the diagram, port map and IP plan.

## 9. Verification

| Command | What it proves |
|---|---|
| `show cdp neighbors` on SW1 | SW2 on Gi1/0; documentation updated to match |
| `show interfaces status` on SW1 | Gi1/0 connected, Gi0/3 disabled (unused) |
| `show ip interface brief` on SW1 | Vlan1 = 192.168.30.2 |
| `show ip route connected` on R1 | 192.168.30.0/24 (not /25) |
| `show ip route static` on R1 | `0.0.0.0/0 [1/0] via 203.0.113.1`, gateway of last resort set |
| `show ip arp 192.168.30.12` on R1 (repeat) | Always PC2's MAC |
| PC3 `ping 198.51.100.1`, PC1 `ping 198.51.100.1` | Every PC reaches the Internet test server |
| PC2 `ping -t`-style long run (`ping 192.168.30.1 -c 100`) | No drops |

## 10. Expected Output

Representative output of the **as-found** state:

```text
SW1# show interfaces status
Port      Name               Status       Vlan       Duplex  Speed Type
Gi0/0     UPLINK to R1 Gi0/0 connected    1            auto   auto RJ45
Gi0/1     STAFF desks        connected    1            auto   auto RJ45
Gi0/2     STAFF desks        connected    1            auto   auto RJ45
Gi0/3     UPLINK to SW2 Gi0/ notconnect   1            auto   auto RJ45
Gi1/0     UNUSED             disabled     1            auto   auto RJ45
```

```text
SW1#
%IP-4-DUPADDR: Duplicate address 192.168.30.12 on Vlan1, sourced by 0050.7966.6802
```

```text
R1# show ip route static
Gateway of last resort is not set
```

(The static default route via 203.0.113.5 is in the running-config but not in the routing table: its next
hop is not reachable through any connected network.)

```text
R1# show ip route connected
      192.168.30.0/24 is variably subnetted, 2 subnets, 2 masks
C        192.168.30.0/25 is directly connected, GigabitEthernet0/0
L        192.168.30.1/32 is directly connected, GigabitEthernet0/0
```

In GNS3/EVE-NG/CML, a port that is *shut down* on the switch may still show the link as up on the
neighbour's side depending on the platform; trust the switch's own `show interfaces status`.

## 11. Troubleshooting Scenarios

The four faults below are pre-loaded. Each one explains part of the user complaints.

**F1 — Uplink cabled to the wrong port (PC3: "no network")**

- *Symptoms:* PC3 cannot reach anything; SW2 is unreachable; PC3 can ping only itself.
- *Evidence:* SW1 Gi0/3 (documented uplink) *notconnect*, Gi1/0 *disabled*; `show cdp neighbors` on SW2
  shows nothing (SW1's Gi1/0 is shut); after `no shutdown` on SW1 Gi1/0 CDP on both switches reports
  SW1 Gi1/0 ↔ SW2 Gi0/0.
- *Root cause:* the contractor patched the uplink into Gi1/0 but configured Gi0/3.
- *Fix (remote, today):* move the uplink configuration to Gi1/0 and shut Gi0/3, then **correct the documentation**.
  Alternative: schedule a site visit to move the cable. Either is acceptable if the documentation
  matches reality afterwards.

**F2 — Gateway mask /25 (PC3: still no Internet after F1)**

- *Symptoms:* PC3 (.150) reaches PC1, PC2 and both switches but not the gateway; PC1 and PC2 (.11, .12) reach R1.
- *Evidence:* `show ip interface Gi0/0` on R1 → 192.168.30.1/25 (covers .0–.127); `show ip route 192.168.30.150`
  on R1 finds no matching route (not even a default route while F4 is present), so R1's replies never
  return to PC3; after F4 is fixed they would leave toward the ISP instead.
- *Root cause:* mask typed as 255.255.255.128.
- *Fix:* `ip address 192.168.30.1 255.255.255.0` on R1 Gi0/0.

**F3 — Duplicate address 192.168.30.12 (PC2: "drops every now and then")**

- *Symptoms:* PC2 loses connectivity intermittently; the ARP entry for .12 on R1 alternates between
  PC2's MAC and SW1's MAC.
- *Evidence:* `%IP-4-DUPADDR` on SW1; `show ip arp` on R1 over time; `show ip interface brief` on SW1.
- *Root cause:* SW1's management SVI was given PC2's address instead of .2.
- *Fix:* `ip address 192.168.30.2 255.255.255.0` on SW1 Vlan1 (the documentation was right — the device
  was wrong). Clear the ARP cache on R1 afterwards (`clear arp-cache`).

**F4 — Default route with an unreachable next hop (PC1: "Internet never worked")**

- *Symptoms:* nobody reaches 198.51.100.1; R1 pings 203.0.113.1 successfully.
- *Evidence:* `show running-config | include ip route` → next hop 203.0.113.5; `show ip route` → *Gateway of
  last resort is not set*. 203.0.113.5 is outside the WAN /30 (203.0.113.0–.3), so the route is not installed.
- *Root cause:* wrong next-hop address (probably copied from another customer's hand-off sheet).
- *Fix:* `no ip route 0.0.0.0 0.0.0.0 203.0.113.5`, `ip route 0.0.0.0 0.0.0.0 203.0.113.1`.

### Mapping complaints to faults

| Complaint | Faults involved |
|---|---|
| PC1 "Internet never worked" | F4 |
| PC2 "drops now and then" | F3 (+ F4 for Internet) |
| PC3 "no network at all" | F1, then F2, then F4 |

## 12. Final Solution

SW1 uses Gi1/0 as the uplink to SW2 (as cabled) and Gi0/3 is shut as unused; SW1's management
address is 192.168.30.2; R1's LAN interface is 192.168.30.1/24; R1's default route points to
203.0.113.1. The corrected diagram (section 4), port map and IP plan replace the contractor's
documentation. Configs: [R1](configs/final/R1.cfg) · [ISP](configs/final/ISP.cfg) ·
[SW1](configs/final/SW1.cfg) · [SW2](configs/final/SW2.cfg).

## 13. Lessons Learned

- Documentation is a hypothesis; CDP/LLDP and interface state are evidence. Verify before you trust.
- "Some hosts work, others do not" on the same switch almost always points to addressing (mask, gateway, duplicate) rather than cabling.
- A static route whose next hop is not on a connected network is silently ignored — always check the routing table, not just the configuration.
- Intermittent problems for one host are classic duplicate-IP symptoms; watch the ARP table over time.
- When you cannot change the cabling, change the configuration *and* the documentation, and record the decision.

### References

- Cisco — Using CDP and LLDP for network discovery (IOS 15M&T CDP guide): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/cdp/configuration/15-mt/cdp-15-mt-book.html>
- RFC 5227 — IPv4 Address Conflict Detection: <https://www.rfc-editor.org/rfc/rfc5227>

## 14. Cleanup and Reset

1. **Keep your corrected documentation and fault report.**
2. **Return to the as-found state** to repeat the lab: on R1, ISP, SW1 and SW2 run `write erase` and `reload`
   (answer `no` to *Save?*), then paste [configs/initial](configs/initial/). Do **not** move the SW1 Gi1/0 – SW2
   Gi0/0 cable — the mismatch with the documented port is part of the exercise.
3. **Or rebuild in one step** in GNS3:
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --start --push-configs --configs initial`,
   or *Delete* the project in `python3 tools/gns3_launcher.py`. CML: stop, wipe and delete the lab.
   Packet Tracer: close without saving.
4. **Hosts:** VPCS `clear ip` and restart; remove SSH keys on the devices with `crypto key zeroize rsa` if reused.
