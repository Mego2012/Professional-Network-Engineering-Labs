# Lab 08-02 — VRF-Lite Basics, a GRE Tunnel inside a VRF and IPsec from Crypto Map to Tunnel Protection

**Scope:** Exam — ENCOR 350-401 v1.2 (2.2.a VRF; 2.2.b GRE and IPsec tunnelling)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-08-02-vrf-lite-gre-basics` |
| Track / Module | CCNP ENCOR — [08 Virtualization: VRF, GRE, IPsec, LISP and VXLAN](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9(3)M (CML-Free/Personal reference image or your own licensed copy); VPCS (free) |
| Exam mapping | ENCOR 350-401 v1.2 — 2.2.a, 2.2.b (also ENARSI 300-410 v1.1 — 1.7 VRF-Lite) |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Create a VRF with `vrf definition`, move an interface into it and observe that the IP address is removed.
- Prove that the VRF and the global table are isolated (`show ip route vrf`, `ping vrf`).
- Build a point-to-point GRE tunnel whose **overlay** is in VRF CORP while its **transport** stays in the global table.
- Measure GRE overhead with DF-bit pings and fix it with `ip mtu` and `ip tcp adjust-mss`.
- Encrypt the GRE traffic with a legacy **crypto map** first, then migrate to **tunnel protection** with an IPsec profile, and compare the two models.

## 2. Scenario

A small company has a head office (HQ-R1) and one branch (BR1-R1), each with a
single Internet connection. Today the user LANs sit in the routers' global routing
table next to the Internet default route. Security asks for two changes: user
traffic must live in its own routing table (VRF CORP) so it can never follow the
Internet default route by accident, and traffic between the sites must be
encrypted. The network team decides on VRF-Lite plus a GRE tunnel (so a routing
protocol can be added later) protected by IPsec.

## 3. Required Devices

| Device | Role | Image (GNS3 / EVE-NG / CML) | Free option | Qty |
|---|---|---|---|---|
| HQ-R1 | HQ router, VRF CORP, tunnel head-end | IOSv 15.9(3)M | CML-Free reference image | 1 |
| BR1-R1 | Branch router, VRF CORP | IOSv 15.9(3)M | CML-Free reference image | 1 |
| INET | Simulated Internet (knows only the /30 links) | IOSv 15.9(3)M | CML-Free reference image | 1 |
| PC1, PC2 | Hosts | VPCS / Alpine Linux | Yes | 2 |

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1 10.0.10.10/24"] -- "eth0 — Gi0/1<br/>10.0.10.0/24 (VRF CORP)" --- HQ["HQ-R1<br/>Lo0 10.0.0.1"]
    HQ -- "Gi0/0 — Gi0/0<br/>203.0.113.0/30 (global)" --- INET["INET"]
    INET -- "Gi0/1 — Gi0/0<br/>203.0.113.4/30 (global)" --- BR["BR1-R1<br/>Lo0 10.1.0.1"]
    BR -- "Gi0/1 — eth0<br/>10.1.10.0/24 (VRF CORP)" --- PC2["PC2 10.1.10.10/24"]
    HQ -. "Tunnel0 GRE + IPsec, VRF CORP<br/>172.16.0.0/30" .- BR
```

## 5. IP Addressing Table

| Device | Interface | VRF | IPv4 | Description |
|---|---|---|---|---|
| HQ-R1 | Lo0 | global | 10.0.0.1/32 | Management |
| HQ-R1 | Gi0/0 | global | 203.0.113.1/30 | Underlay, tunnel source |
| HQ-R1 | Gi0/1 | CORP | 10.0.10.1/24 | HQ LAN gateway |
| HQ-R1 | Tunnel0 | CORP | 172.16.0.1/30 | GRE overlay |
| BR1-R1 | Lo0 | global | 10.1.0.1/32 | Management |
| BR1-R1 | Gi0/0 | global | 203.0.113.5/30 | Underlay, tunnel source |
| BR1-R1 | Gi0/1 | CORP | 10.1.10.1/24 | Branch LAN gateway |
| BR1-R1 | Tunnel0 | CORP | 172.16.0.2/30 | GRE overlay |
| INET | Gi0/0 | global | 203.0.113.2/30 | To HQ-R1 |
| INET | Gi0/1 | global | 203.0.113.6/30 | To BR1-R1 |
| PC1 | eth0 | — | 10.0.10.10/24, gw 10.0.10.1 | HQ host |
| PC2 | eth0 | — | 10.1.10.10/24, gw 10.1.10.1 | Branch host |

## 6. VLAN Table

Not applicable — the LANs are routed interfaces; separation is done at Layer 3 with a VRF.

## 7. Configuration Files

| Device | Initial (start here) | Final solution |
|---|---|---|
| HQ-R1 | [configs/initial/HQ-R1.cfg](configs/initial/HQ-R1.cfg) | [configs/final/HQ-R1.cfg](configs/final/HQ-R1.cfg) |
| BR1-R1 | [configs/initial/BR1-R1.cfg](configs/initial/BR1-R1.cfg) | [configs/final/BR1-R1.cfg](configs/final/BR1-R1.cfg) |
| INET | [configs/initial/INET.cfg](configs/initial/INET.cfg) | [configs/final/INET.cfg](configs/final/INET.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml). Build it with
`python3 tools/gns3_lab.py build ccnp-enterprise/encor/08-vrf-gre-and-ipsec/labs/encor-lab-08-02-vrf-lite-gre-basics --configs initial`
or `python3 tools/cml_lab.py export ...` (see `docs/lab-platforms/`).

## 8. Implementation Steps

**Task 1 — Baseline the flat design.** Load the initial configs and set the PCs
(`ip 10.0.10.10/24 10.0.10.1` on PC1, `ip 10.1.10.10/24 10.1.10.1` on PC2).

```text
HQ-R1# show ip route
HQ-R1# ping 203.0.113.5 source GigabitEthernet0/0
PC1> ping 10.1.10.10
```

The underlay ping works. PC1 → PC2 fails: the LAN routes follow the default route
to INET, which drops them. Note that the LAN and the Internet default share one
table — exactly what security wants to stop.

**Task 2 — Create VRF CORP and move the LAN into it (both routers).**

```text
vrf definition CORP
 description Corporate users - separate routing table
 rd 65001:100
 address-family ipv4
 exit-address-family
!
interface GigabitEthernet0/1
 vrf forwarding CORP
```

IOS prints `% Interface GigabitEthernet0/1 IPv4 disabled and address(es) removed due to enabling VRF CORP`.
Re-apply the address (`ip address 10.0.10.1 255.255.255.0` on HQ-R1, `10.1.10.1` on BR1-R1).
Then compare the tables:

```text
HQ-R1# show vrf
HQ-R1# show ip route              ! 10.0.10.0/24 is gone from the global table
HQ-R1# show ip route vrf CORP     ! only C/L routes for 10.0.10.0/24, no default route
HQ-R1# ping 10.0.10.10            ! fails - global table does not know the LAN
HQ-R1# ping vrf CORP 10.0.10.10   ! succeeds
```

**Task 3 — Build the GRE tunnel in the VRF (both routers).** The tunnel interface
is in CORP, but `tunnel source`/`tunnel destination` are looked up in the global
table (no `tunnel vrf` command), so the underlay default route carries the GRE packets.

```text
interface Tunnel0
 vrf forwarding CORP
 ip address 172.16.0.1 255.255.255.252          ! .2 on BR1-R1
 tunnel source GigabitEthernet0/0
 tunnel destination 203.0.113.5                 ! 203.0.113.1 on BR1-R1
!
ip route vrf CORP 10.1.10.0 255.255.255.0 Tunnel0 172.16.0.2   ! HQ-R1
ip route vrf CORP 10.0.10.0 255.255.255.0 Tunnel0 172.16.0.1   ! BR1-R1
```

Verify with `show interfaces Tunnel0 | include line protocol|Tunnel source|Tunnel protocol`
and `ping vrf CORP 172.16.0.2`, then `PC1> ping 10.1.10.10` (now works).

**Task 4 — Measure the GRE overhead.** Before changing the MTU, find the largest
packet that crosses the tunnel without fragmentation:

```text
HQ-R1# ping vrf CORP 10.1.10.1 size 1476 df-bit    ! succeeds (1476 + 20 outer IP + 4 GRE = 1500)
HQ-R1# ping vrf CORP 10.1.10.1 size 1477 df-bit    ! fails: "M" (could not fragment)
HQ-R1# show interfaces Tunnel0 | include MTU
```

Record the values: tunnel IP MTU 1476 by default = 1500 − 24 bytes of GRE/IP.
IPsec will add roughly 50–60 more bytes, so set a safe value on both routers:

```text
interface Tunnel0
 ip mtu 1400
 ip tcp adjust-mss 1360
```

**Task 5 — Encrypt with a legacy crypto map (both routers).** First the policy-based model:
the crypto ACL selects GRE (protocol 47) between the two public addresses, and the
map is applied to the **physical** interface.

```text
crypto isakmp policy 10
 encryption aes 256
 hash sha256
 authentication pre-share
 group 14
crypto isakmp key CHANGE_ME_LAB_ONLY address 203.0.113.5          ! .1 on BR1-R1
crypto ipsec transform-set TS-AES256 esp-aes 256 esp-sha256-hmac
 mode transport
ip access-list extended CRYPTO-GRE
 permit gre host 203.0.113.1 host 203.0.113.5                     ! mirrored on BR1-R1
crypto map CMAP 10 ipsec-isakmp
 set peer 203.0.113.5
 set transform-set TS-AES256
 match address CRYPTO-GRE
interface GigabitEthernet0/0
 crypto map CMAP
```

Send traffic (`PC1> ping 10.1.10.10 -c 20`) and check `show crypto isakmp sa`
(QM_IDLE) and `show crypto ipsec sa | include ident|pkts` — the proxy identities
are `203.0.113.1/255.255.255.255/47/0` and `203.0.113.5/.../47/0`, and the
encaps/decaps counters rise.

**Task 6 — Migrate to tunnel protection (both routers).** Remove the crypto map and
attach an IPsec profile to the tunnel instead. No crypto ACL is needed: the
profile protects whatever the tunnel carries.

```text
interface GigabitEthernet0/0
 no crypto map CMAP
no crypto map CMAP 10
no ip access-list extended CRYPTO-GRE
!
crypto ipsec profile GRE-PROTECT
 set transform-set TS-AES256
interface Tunnel0
 tunnel protection ipsec profile GRE-PROTECT
```

Run `clear crypto session`, generate traffic again and compare
`show crypto session detail` and `show crypto ipsec sa interface Tunnel0` with
your Task 5 notes. Fill in this comparison as the deliverable of the lab:

| Question | Crypto map (Task 5) | Tunnel protection (Task 6) |
|---|---|---|
| Where is the crypto applied? | | |
| What selects the traffic to encrypt? | | |
| What must change when a new LAN is added at a site? | | |
| Which output shows the SA bound to Tunnel0? | | |

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show vrf` / `show vrf detail CORP` | HQ-R1 | Gi0/1 and Tu0 are in CORP; RD 65001:100 |
| `show ip route` | HQ-R1 | Global table holds only Lo0, Gi0/0 and the default route — no LAN prefixes |
| `show ip route vrf CORP` | HQ-R1 | `S 10.1.10.0/24 [1/0] via 172.16.0.2, Tunnel0`; no default route |
| `show interfaces Tunnel0` | HQ-R1 | `line protocol is up`, `Tunnel protocol/transport GRE/IP`, `Tunnel protection via IPSec (profile "GRE-PROTECT")` |
| `ping vrf CORP 10.1.10.1 size 1372 df-bit` | HQ-R1 | 1372-byte packets cross the tunnel at `ip mtu 1400` with IPsec overhead |
| `show crypto isakmp sa` | HQ-R1 | One SA `203.0.113.5 203.0.113.1 QM_IDLE ACTIVE` |
| `show crypto ipsec sa interface Tunnel0` | HQ-R1 | Transport mode, protocol 47 identities, encaps/decaps increasing |
| `ping 10.1.10.10` | PC1 | End-to-end reachability through the encrypted VRF overlay |

## 10. Expected Output

Representative output (counters, timers and SPIs will differ):

```text
HQ-R1# show ip route vrf CORP

Routing Table: CORP
Gateway of last resort is not set

      10.0.0.0/8 is variably subnetted, 3 subnets, 2 masks
C        10.0.10.0/24 is directly connected, GigabitEthernet0/1
L        10.0.10.1/32 is directly connected, GigabitEthernet0/1
S        10.1.10.0/24 [1/0] via 172.16.0.2, Tunnel0
      172.16.0.0/16 is variably subnetted, 2 subnets, 2 masks
C        172.16.0.0/30 is directly connected, Tunnel0
L        172.16.0.1/32 is directly connected, Tunnel0
```

```text
HQ-R1# show interfaces Tunnel0 | include line protocol|Tunnel source|Tunnel protocol|protection
Tunnel0 is up, line protocol is up
  Tunnel source 203.0.113.1 (GigabitEthernet0/0), destination 203.0.113.5
  Tunnel protocol/transport GRE/IP
  Tunnel protection via IPSec (profile "GRE-PROTECT")
```

```text
HQ-R1# ping vrf CORP 10.1.10.1 size 1477 df-bit      ! Task 4, before ip mtu 1400
Type escape sequence to abort.
Sending 5, 1477-byte ICMP Echos to 10.1.10.1, timeout is 2 seconds:
Packet sent with the DF bit set
M.M.M
Success rate is 0 percent (0/5)
```

```text
HQ-R1# show crypto ipsec sa interface Tunnel0 | include ident|pkts|settings
   local  ident (addr/mask/prot/port): (203.0.113.1/255.255.255.255/47/0)
   remote ident (addr/mask/prot/port): (203.0.113.5/255.255.255.255/47/0)
    #pkts encaps: 25, #pkts encrypt: 25, #pkts digest: 25
    #pkts decaps: 25, #pkts decrypt: 25, #pkts verify: 25
        in use settings ={Transport, }
```

## 11. Troubleshooting Scenarios

**Fault A — Address lost after `vrf forwarding`.**

- *Break it:* on BR1-R1 run `interface GigabitEthernet0/1` → `no vrf forwarding CORP` → `vrf forwarding CORP` and do not re-apply the address.
- *Symptoms:* PC2 cannot ping its gateway; `show ip interface brief` shows Gi0/1 `unassigned`.
- *Diagnose:* `show ip interface brief`, `show vrf`.
- *Root cause / fix:* changing the VRF of an interface deletes its IPv4 address; re-enter `ip address 10.1.10.1 255.255.255.0`.

**Fault B — Static route in the wrong table.**

- *Break it:* on HQ-R1 remove `ip route vrf CORP 10.1.10.0 ...` and add `ip route 10.1.10.0 255.255.255.0 Tunnel0 172.16.0.2` (no `vrf`).
- *Symptoms:* PC1 → PC2 fails; IOS may accept the route but `show ip route 10.1.10.0` shows nothing usable, and `show ip route vrf CORP 10.1.10.0` says `% Subnet not in table`.
- *Diagnose:* `show ip route vrf CORP`, `show running-config | include ip route`.
- *Root cause / fix:* routes must be installed in the VRF that owns the ingress interface; use `ip route vrf CORP ...`.

**Fault C — Crypto ACL not mirrored (Task 5 model).**

- *Break it:* on BR1-R1 write the crypto ACL as `permit ip 10.1.10.0 0.0.0.255 10.0.10.0 0.0.0.255`.
- *Symptoms:* IKE phase 1 comes up but phase 2 fails; `show crypto ipsec sa` has no inbound SA; `debug crypto ipsec` (lab only) shows *proxy identities not supported*.
- *Root cause / fix:* the protected traffic is GRE between the public addresses, not the inner LAN traffic; mirror `permit gre host 203.0.113.5 host 203.0.113.1`. Tunnel protection (Task 6) removes this class of fault.

## 12. Final Solution

Both site routers hold VRF CORP (RD 65001:100) with the LAN and Tunnel0. Tunnel0
is GRE sourced from Gi0/0 in the global table, IP MTU 1400/MSS 1360, protected by
IPsec profile GRE-PROTECT (IKEv1 AES-256/SHA-256/DH 14, ESP AES-256/SHA-256
transport mode). Static routes inside the VRF point across the tunnel; the global
table carries only the underlay default route. Configs:
[HQ-R1](configs/final/HQ-R1.cfg) · [BR1-R1](configs/final/BR1-R1.cfg) · [INET](configs/final/INET.cfg).

## 13. Lessons Learned

- A VRF is a separate RIB/FIB; `vrf forwarding` erases the interface address, and every `show`/`ping`/route command needs the `vrf` keyword.
- A tunnel has two contexts: the overlay (the tunnel interface's VRF) and the transport (global unless `tunnel vrf` is set — see Lab 08-03).
- GRE costs 24 bytes; IPsec adds more. Measure with DF-bit pings, then set `ip mtu` and `ip tcp adjust-mss`.
- Crypto maps select traffic with ACLs that must mirror each other; tunnel protection encrypts everything routed into the tunnel and is the modern choice.

> **ملاحظة:** واجهة النفق تنتمي إلى الـ VRF، لكن عنوان المصدر والوجهة يُبحث عنهما في الجدول العام ما لم يُضبط `tunnel vrf`.

## 14. Cleanup and Reset

- To repeat the lab, paste the `configs/initial/*.cfg` files after `configure replace` or erase the startup configuration (`write erase` and `reload`) on each router.
- Remove crypto objects if you only want to repeat Tasks 5–6: `no crypto ipsec profile GRE-PROTECT`, `no crypto ipsec transform-set TS-AES256`, `no crypto isakmp policy 10`, `no crypto isakmp key CHANGE_ME_LAB_ONLY address <peer>`, then `clear crypto session`.
- In GNS3/EVE-NG/CML, stop and delete the project or lab when finished to free host memory.
