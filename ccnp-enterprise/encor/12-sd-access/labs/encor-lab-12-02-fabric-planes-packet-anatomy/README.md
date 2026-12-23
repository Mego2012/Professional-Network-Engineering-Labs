# Lab 12-02 — SD-Access Planes in the Packet: LISP Control Messages, VXLAN-GPO Headers and the MTU Budget

**Scope:** Exam — ENCOR 350-401 v1.2 (1.3.a SD-Access control and data plane elements; 2.3.a LISP; 2.3.b VXLAN)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-12-02-fabric-planes-packet-anatomy` |
| Track / Module | CCNP ENCOR — [12 SD-Access](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level`) |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | CML, EVE-NG, GNS3 (Cat8000v) + Wireshark; any workstation with Python/scapy |
| Requirements | Catalyst 8000V 17.9+ (CML reference platform or your own licensed image); Wireshark/tshark, Python 3.9+ and scapy 2.5+ (all free). 6 nodes — replace H2 with a loopback to fit CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 1.3.a, 2.3.a, 2.3.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`; the scapy script was run to build and decode its pcap; the fabric was not executed on an emulator |

> **Honest scope statement.** Lab 12-01 built the LISP control plane on Cat8000v with the native
> LISP data plane (UDP 4341). Real SD-Access edges (Catalyst 9000) use VXLAN-GPO (UDP 4789) and
> carry the SGT in the header; no free image produces that. Part A captures the parts that do run
> (LISP control messages, LISP data encapsulation, underlay MTU). Part B builds byte-exact
> VXLAN-GPO frames with scapy so you can decode the real header format in Wireshark.

## 1. Objective

- Identify each SD-Access control plane message on the wire: Map-Register, Map-Notify, Map-Request, Map-Reply.
- Prove that the intermediate node forwards fabric traffic without any EID routes (underlay vs overlay).
- Measure the registration interval and map-cache TTL, and trigger on-demand resolution.
- Build and decode VXLAN-GPO frames: VNI for macro-segmentation, Group Policy ID (SGT) for micro-segmentation, L3 vs L2 VNIs.
- Calculate the 50-byte VXLAN overhead and verify the underlay MTU requirement with DF-bit pings.

## 2. Scenario

The network operations team will support the new SD-Access fabric but has only ever troubleshot
traditional campuses. The fabric architect asks you to build a "packet anatomy" reference: real
captures of the control plane, decoded data plane headers, and a proven MTU rule, so that tier-2
engineers recognise every packet type in a capture taken on any fabric link.

## 3. Required Devices

| Device | SD-Access role | Image | Free option | Qty |
|---|---|---|---|---|
| CP-BN1 | Control-plane node (LISP MS/MR) | Cat8000v 17.9+ | CML-Free reference platform | 1 |
| INT1 | Intermediate node — capture point | Cat8000v 17.9+ | CML-Free reference platform | 1 |
| EDGE1, EDGE2 | Edge nodes (xTR) | Cat8000v 17.9+ | CML-Free reference platform | 2 |
| H1, H2 | Endpoints | Alpine Linux or VPCS | Free | 2 |
| Workstation | Wireshark/tshark, Python 3 + scapy | Any OS | Free | 1 (not in topology) |

## 4. Topology

```mermaid
flowchart TB
    CP["CP-BN1<br/>RLOC 10.0.0.1<br/>MS/MR"] -- "Gi1 10.255.12.4/31 — Gi3 .5<br/>MTU 9100 (capture C1)" --- INT1["INT1<br/>10.0.0.2"]
    INT1 -- "Gi1 .1 — Gi1 10.255.12.0/31<br/>MTU 9100 (capture C2)" --- E1["EDGE1<br/>RLOC 10.0.0.11"]
    INT1 -- "Gi2 .3 — Gi1 10.255.12.2/31<br/>MTU 9100" --- E2["EDGE2<br/>RLOC 10.0.0.12"]
    E1 -- "Gi2 10.0.10.1/24 (EID)" --- H1["H1 10.0.10.10"]
    E2 -- "Gi2 10.0.20.1/24 (EID)" --- H2["H2 10.0.20.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | MTU | Description |
|---|---|---|---|---|
| CP-BN1 | Loopback0 | 10.0.0.1/32 | — | RLOC, MS/MR |
| CP-BN1 | Gi1 | 10.255.12.4/31 | 9100 | to INT1 Gi3 |
| INT1 | Loopback0 | 10.0.0.2/32 | — | Router ID |
| INT1 | Gi1 / Gi2 / Gi3 | 10.255.12.1/31, .3/31, .5/31 | 9100 | to EDGE1, EDGE2, CP-BN1 |
| EDGE1 | Loopback0 / Gi1 / Gi2 | 10.0.0.11/32, 10.255.12.0/31, 10.0.10.1/24 | —/9100/1500 | RLOC, underlay, EID pool |
| EDGE2 | Loopback0 / Gi1 / Gi2 | 10.0.0.12/32, 10.255.12.2/31, 10.0.20.1/24 | —/9100/1500 | RLOC, underlay, EID pool |
| H1 / H2 | eth0 | 10.0.10.10/24, 10.0.20.10/24 | 1500 | Endpoints |

Values used in the scapy part: L3 VNIs 4099 (CORP) and 4100 (IOT), L2 VNI 8188, SGT 17 Employees,
SGT 30 Cameras, anycast gateway MAC `0000.0c9f.f00a`.

## 6. VLAN Table

Not applicable on the emulated devices (routed underlay, untagged EID interfaces). In the VXLAN-GPO
part, L2 VNI 8188 represents an SD-Access Layer 2 VN mapped to access VLAN 1021 on the edges.

## 7. Configuration Files

| Device | Final configuration |
|---|---|
| CP-BN1 | [configs/final/CP-BN1.cfg](configs/final/CP-BN1.cfg) |
| INT1 | [configs/final/INT1.cfg](configs/final/INT1.cfg) |
| EDGE1 | [configs/final/EDGE1.cfg](configs/final/EDGE1.cfg) |
| EDGE2 | [configs/final/EDGE2.cfg](configs/final/EDGE2.cfg) |
| Script | [scripts/vxlan_gpo_lab.py](scripts/vxlan_gpo_lab.py) |

The configs are those of [Lab 12-01](../encor-lab-12-01-lisp-fabric-isis-underlay/README.md) plus
`mtu 9100` on every underlay interface.

## 8. Implementation Steps

### Part A — Control plane and LISP data plane on the wire

**Task 1 — Bring up the fabric** with the final configs (or finish Lab 12-01 and add Task 5's MTU
later). Verify `show isis neighbors` on INT1 (three `UP`) and `show lisp site` on CP-BN1 (both EID
prefixes `yes` registered).

**Task 2 — Capture registration.** Start a capture on link C1 (INT1 Gi3 ↔ CP-BN1). Force a fresh
registration from EDGE1: `router lisp` → `service ipv4` → `no etr`, wait 10 s, then `etr`. Display filter `udp.port == 4342`. Identify:

- the **Map-Register** from 10.0.0.11 (type 3), its EID record, RLOC, TTL and the authentication data;
- the **Map-Notify** (type 4) the MS returns (want-map-notify bit set by IOS XE);
- the periodic re-registration — measure the interval between two Map-Registers.

**Task 3 — Capture on-demand resolution.** Keep C1 running and add C2 (EDGE1 ↔ INT1). On EDGE1:
`clear ip lisp instance-id 4099 map-cache`. From H1 ping H2. Identify the **Map-Request** (type 1,
from EDGE1 to the MR, encapsulated in an *Encapsulated Control Message*) and the **Map-Reply**
(type 2) — note who sends the reply in this design (MS proxy-reply or EDGE2 directly) and the
record TTL.

**Task 4 — Underlay is not the overlay.** On C2 filter `udp.port == 4341`: the outer header is
RLOC→RLOC (10.0.0.11→10.0.0.12), the inner header is H1→H2. Then on INT1:

```text
INT1# show ip route 10.0.20.10
INT1# show ip route 10.0.0.12
```

The EID lookup fails, the RLOC lookup succeeds — INT1 forwards purely on the outer header.

**Task 5 — Underlay MTU.** Overlay headers grow every packet. Test from EDGE1 between RLOCs:

```text
EDGE1# ping 10.0.0.12 source Loopback0 size 1550 df-bit
```

With `mtu 9100` on all underlay links it succeeds. Remove `mtu 9100` from INT1 Gi2 and repeat:
it fails (`M` = fragmentation needed). Restore the MTU. If your hypervisor's virtual links do not
pass jumbo frames, the 1550 ping fails even with `mtu 9100`; record that as a platform limit.

### Part B — VXLAN-GPO, the SD-Access data plane

**Task 6 — Build the frames.**

```bash
python3 -m pip install --user scapy
python3 scripts/vxlan_gpo_lab.py build --out fabric-dataplane.pcap
```

**Task 7 — Decode in Wireshark / tshark.** Open the pcap (Wireshark decodes UDP 4789 as VXLAN).
For each frame record outer source/destination RLOC, VNI, whether the G flag is set, the Group
Policy ID, and the inner packet:

```bash
tshark -r fabric-dataplane.pcap -Y vxlan -T fields \
  -e ip.src -e ip.dst -e vxlan.vni -e vxlan.flags.g -e vxlan.gbp
python3 scripts/vxlan_gpo_lab.py decode fabric-dataplane.pcap
```

Answer: which frames belong to the same VN? Which frame is an L2 VN frame and how can you tell?
Which outer destination shows traffic leaving the fabric through the border?

**Task 8 — MTU budget.**

```bash
python3 scripts/vxlan_gpo_lab.py budget --inner-mtu 1500 --underlay-mtu 1500
python3 scripts/vxlan_gpo_lab.py budget --inner-mtu 1500 --underlay-mtu 9100
```

Reconcile the 50 bytes with Task 5 and with the "MTU 9100" design rule (headroom for wireless
CAPWAP-to-VXLAN and future headers).

**Task 9 — Map every packet to its plane.** Complete the table in section 10 for all packet types
you captured or built.

## 9. Verification

| Check | Proves |
|---|---|
| `show lisp site` (CP-BN1) | Both edges registered (control plane) |
| `show ip lisp instance-id 4099 map-cache` (EDGE1) | 10.0.20.0/24 learnt on demand with RLOC 10.0.0.12 and a TTL |
| Capture C1 | Map-Register + Map-Notify pairs; re-registration interval ≈ 60 s |
| Capture C2 after map-cache clear | One Map-Request / Map-Reply exchange, then UDP 4341 data |
| `show ip route 10.0.20.10` (INT1) | No EID route on the intermediate node |
| `ping 10.0.0.12 source Loopback0 size 1550 df-bit` | Succeeds only with 9100-byte underlay on every hop |
| `vxlan_gpo_lab.py decode` and tshark | VNI 4099/4100/8188 and SGT 17/30 read back from the headers |
| `vxlan_gpo_lab.py budget` | Exit 2 for a 1500-byte underlay, 0 for 9100 |

## 10. Expected Output

Representative registration on CP-BN1 (values vary):

```text
CP-BN1# show lisp site
LISP Site Registration Information
* = Some locators are down or unreachable

Site Name      Last      Up     Who Last             Inst     EID Prefix
               Register         Registered           ID
FABRIC-SITE    00:00:41  yes    10.0.0.11:23456      4099     10.0.10.0/24
               00:00:38  yes    10.0.0.12:34567      4099     10.0.20.0/24
```

Representative map-cache on EDGE1 after Task 3:

```text
EDGE1# show ip lisp instance-id 4099 map-cache
LISP IPv4 Mapping Cache for EID-table default (IID 4099), 2 entries

0.0.0.0/0, uptime: 00:12:03, expires: never, via static-send-map-request
  Negative cache entry, action: send-map-request
10.0.20.0/24, uptime: 00:00:07, expires: 23:59:52, via map-reply, complete
  Locator    Uptime    State  Pri/Wgt  Encap-IID
  10.0.0.12  00:00:07  up      10/10        -
```

`decode` output:

```text
 #    outer src -> outer dst      VNI  SGT  G  inner
 1    10.0.0.11 -> 10.0.0.12     4099   17  y  IP / ICMP 10.0.10.10 > 10.0.20.10 echo-request 0
 2    10.0.0.11 -> 10.0.0.1      4099   17  y  IP / TCP 10.0.10.10:51000 > 10.0.100.20:https S
 3    10.0.0.12 -> 10.0.0.1      4100   30  y  IP / UDP 10.0.30.20:50000 > 10.0.130.5:rtsp
 4    10.0.0.11 -> 10.0.0.12     8188   17  y  Ether / ARP who has 10.0.10.11 says 10.0.10.10
```

`budget` with a 1500-byte underlay:

```text
host IP MTU 1500 -> inner frame 1514 B -> outer IP packet 1550 B
underlay IP MTU 1500: DOES NOT FIT
largest host IP MTU that fits: 1450 B (VXLAN overhead = 50 B incl. inner Ethernet)
```

Plane map (Task 9 key):

| Packet | Port | Plane | Element that sends it |
|---|---|---|---|
| IS-IS hello / LSP | (L2, no IP) | Underlay control | Every fabric node |
| Map-Register / Map-Notify | UDP 4342 | Overlay control (LISP) | Edge (ETR) → CP node (MS) and back |
| Map-Request / Map-Reply | UDP 4342 | Overlay control (LISP) | Edge (ITR) → CP node (MR) → reply |
| LISP data | UDP 4341 | Overlay data (this lab) | Edge ↔ edge |
| VXLAN-GPO | UDP 4789 | Overlay data + policy (SD-Access) | Edge/border VTEPs; SGT carried in the Group Policy ID |

Answer to Task 3: no `proxy-reply` is configured, so the MS forwards the Map-Request to the
registering ETR and **EDGE2 (10.0.0.12) sends the Map-Reply straight to EDGE1** — you see it on C2,
not on C1; record TTL 1440 minutes (24 h, matching `expires: 23:59:52`). SD-Access CP nodes usually
answer with proxy replies instead.

Answers to Task 7: frames 1 and 2 share VN CORP (VNI 4099); frame 4 is an L2 VN frame — VNI from
the L2 range and an inner Ethernet frame that is ARP rather than an IP packet routed by the anycast
gateway MAC; frames 2 and 3 go to 10.0.0.1, the border.

## 11. Troubleshooting Scenarios

**Scenario A — wrong registration key.** On EDGE2 re-enter the ETR
map-server line with a key that differs from the site key on CP-BN1 (for example append one character
to the placeholder). Symptom: in C1 Map-Registers from 10.0.0.12
continue but no Map-Notify answers them; `show lisp site` shows 10.0.20.0/24 `no`; `debug lisp control-plane map-server-registration-errors`
on CP-BN1 reports an authentication failure. Fix: restore `CHANGE_ME_LAB_ONLY` on both sides.

**Scenario B — partial MTU change.** Leave INT1 Gi2 at 1500. Symptom: small pings H1→H2 work;
`ping 10.0.0.12 source Loopback0 size 1550 df-bit` fails; with VXLAN this would silently drop
full-size user frames. Diagnose: DF-bit ping hop by hop. Fix: consistent 9100 MTU.

**Scenario C — missing G flag.** Edit the script to use `flags="Instance"` and rebuild. Symptom:
Wireshark shows no Group Policy ID; `decode` prints SGT `-`. Meaning: a device that does not
support GPO strips the tag, so egress SGACL enforcement cannot use the source group.

## 12. Final Solution

The fabric is the 12-01 LISP design with a 9100-byte underlay. The captures show registration
(Map-Register/Map-Notify every ~60 s), on-demand resolution (Map-Request/Map-Reply with a 24 h TTL)
and RLOC-to-RLOC encapsulation that the intermediate node forwards without EID state. The scapy
frames show the SD-Access VXLAN-GPO header: VNI per VN, SGT in the Group Policy ID, 50 bytes of
overhead. Configs in [configs/final](configs/final/CP-BN1.cfg) and the script in
[scripts/vxlan_gpo_lab.py](scripts/vxlan_gpo_lab.py).

## 13. Lessons Learned

- In captures: UDP 4342 is LISP control, 4341 LISP data, 4789 VXLAN — three different planes.
- Intermediate nodes need only RLOC reachability; that is what keeps the underlay simple and stable.
- The VNI gives macro-segmentation, the Group Policy ID gives micro-segmentation in the same header.
- Plan the underlay MTU for the overlay (≥ 1550, 9100 recommended) on every hop.

> **ملاحظة:** الـ VNI يحدد الشبكة الافتراضية (VN)، أما الـ Group Policy ID في ترويسة VXLAN-GPO فيحمل الـ SGT الخاص بالمصدر؛ لذلك تنتقل السياسة مع الحزمة عبر الـ fabric.

## 14. Cleanup and Reset

1. Stop all captures and delete local pcaps (`rm fabric-dataplane.pcap` and saved captures) — they contain lab addresses only but are not needed.
2. Restore any changed key or MTU (Scenarios A/B) or reload `configs/final`.
3. To reuse the routers: `no router lisp`, `no router isis UNDERLAY`, and `no mtu` on the underlay interfaces.
4. Uninstall scapy if installed only for this lab (`python3 -m pip uninstall scapy`), or delete the CML/GNS3 project.
