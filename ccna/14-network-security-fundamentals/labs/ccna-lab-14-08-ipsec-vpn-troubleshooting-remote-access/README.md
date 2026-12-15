# Lab 14-08 — Multi-Site IPsec VPN Troubleshooting and a Remote-Access VPN Design

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-14-08-ipsec-vpn-troubleshooting-remote-access` |
| Track / Module | CCNA — [14 Network Security Fundamentals](../../README.md) |
| Level | 3 Advanced — five-fault hunt on a hub-and-spoke VPN plus a remote-access design review |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 ×4 (CML reference image; CML-Free uses IOL-XE), VPCS/Alpine hosts (free); 7 nodes — on CML-Free replace the PCs with router-sourced pings (4 nodes), see section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 5.5 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Troubleshoot a hub-and-spoke, policy-based IPsec VPN with **five independent faults**, layer by layer: underlay
  reachability → IKE phase 1 → IKE phase 2 → traffic selection and NAT → interface binding.
- Read the state machines (`MM_NO_STATE`, `MM_KEY_EXCH`, `QM_IDLE`), SA counters (`#pkts encaps/decaps`) and
  `debug crypto` messages to locate each fault without guessing.
- Explain why **NAT must exempt VPN traffic** when a crypto map and PAT share one interface.
- Design a **remote-access VPN** for mobile staff against explicit criteria (client, protocol, authentication, address
  pool, split tunnelling, NAT traversal, logging) and contrast it with the site-to-site design you just repaired.

## 2. Scenario

HQ has two branches. BR1 has been on the VPN for a year; BR2 was added last week by a contractor, and on the same day
someone "aligned the crypto settings" on BR1. Now:

- HQ ↔ BR1 is down.
- HQ ↔ BR2 never worked.
- Internet access works from all sites.

The ticket also asks for a design proposal: 40 sales staff will work from customer sites and home from next quarter and
need access to the CRM at HQ. You first restore the site-to-site VPN, then deliver the remote-access design.

Rules of engagement: change one thing at a time, write down the hypothesis, the test and the result in a
troubleshooting log (deliverable D1), and do not rebuild a router from the final configs.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| HQ-R1 | Hub: crypto map entries to BR1 and BR2, PAT | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| ISP | Simulated provider | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| BR1-R1 | Spoke 1, PAT | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| BR2-R1 | Spoke 2, PAT | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| PC-HQ, PC-BR1, PC-BR2 | Test hosts .10 on each LAN | VPCS or Alpine Linux | 3 |

> **Requirements and licensing:** IOSv is a Cisco CML reference platform image (CML Personal/Enterprise; GNS3/EVE-NG
> need a legally obtained copy); CML-Free substitutes IOL-XE. The full lab has **7 nodes**; on CML-Free omit the three
> PCs and test with router-sourced pings (`ping 10.2.10.1 source GigabitEthernet0/0` from HQ-R1) — every step and fault
> still works with 4 nodes. VPCS and Alpine are free. The remote-access design (Task 8) needs no equipment.
> Packet Tracer is not suitable (limited IKE algorithms and debugs).

## 4. Topology

```mermaid
flowchart LR
    PCHQ["PC-HQ<br/>10.0.10.10"] -- "10.0.10.0/24" --- HQ["HQ-R1<br/>Gi0/0 10.0.10.1<br/>Gi0/1 203.0.113.1/30<br/>CMAP-WAN 10 → BR1, 20 → BR2"]
    HQ -- "Gi0/1 — 203.0.113.0/30 — Gi0/0" --- ISP["ISP<br/>Lo0 192.0.2.1/32"]
    ISP -- "Gi0/1 — 198.51.100.0/30 — Gi0/1" --- BR1["BR1-R1<br/>Gi0/1 198.51.100.1<br/>Gi0/0 10.1.10.1"]
    ISP -- "Gi0/2 — 192.0.2.4/30 — Gi0/1" --- BR2["BR2-R1<br/>Gi0/1 192.0.2.5<br/>Gi0/0 10.2.10.1"]
    BR1 -- "10.1.10.0/24" --- PCB1["PC-BR1<br/>10.1.10.10"]
    BR2 -- "10.2.10.0/24" --- PCB2["PC-BR2<br/>10.2.10.10"]
    HQ -. "IPsec" .- BR1
    HQ -. "IPsec" .- BR2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| HQ-R1 | Gi0/0 | 10.0.10.1/24 | — | HQ LAN, NAT inside |
| HQ-R1 | Gi0/1 | 203.0.113.1/30 | 203.0.113.2 | WAN, NAT outside, crypto map |
| ISP | Gi0/0 / Gi0/1 / Gi0/2 | 203.0.113.2/30 / 198.51.100.2/30 / 192.0.2.6/30 | — | Provider links |
| ISP | Loopback0 | 192.0.2.1/32 | — | Simulated Internet host |
| BR1-R1 | Gi0/1 / Gi0/0 | 198.51.100.1/30 / 10.1.10.1/24 | 198.51.100.2 | Spoke 1 |
| BR2-R1 | Gi0/1 / Gi0/0 | 192.0.2.5/30 / 10.2.10.1/24 | 192.0.2.6 | Spoke 2 |
| PC-HQ / PC-BR1 / PC-BR2 | eth0 | 10.0.10.10 / 10.1.10.10 / 10.2.10.10 (/24) | .1 of the LAN | Test hosts |

## 6. VLAN Table

Not applicable — all segments are routed links or single untagged LANs; the lab has no switches or VLANs.

## 7. Configuration Files

| Device | Initial (faulty) | Final (solution) |
|---|---|---|
| HQ-R1 | [initial/HQ-R1.cfg](configs/initial/HQ-R1.cfg) | [final/HQ-R1.cfg](configs/final/HQ-R1.cfg) |
| ISP | [initial/ISP.cfg](configs/initial/ISP.cfg) | [final/ISP.cfg](configs/final/ISP.cfg) |
| BR1-R1 | [initial/BR1-R1.cfg](configs/initial/BR1-R1.cfg) | [final/BR1-R1.cfg](configs/final/BR1-R1.cfg) |
| BR2-R1 | [initial/BR2-R1.cfg](configs/initial/BR2-R1.cfg) | [final/BR2-R1.cfg](configs/final/BR2-R1.cfg) |

Do not open the final configs or section 11 until you have finished Task 7. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Load the initial configs and record the symptoms.** Apply the four initial configs (replace the
placeholders with the same lab key everywhere) and the PC addresses. Fill a symptom matrix:

| Test | Result |
|---|---|
| PC-HQ → 192.0.2.1, PC-BR1 → 192.0.2.1, PC-BR2 → 192.0.2.1 | |
| PC-HQ → PC-BR1, PC-BR1 → PC-HQ | |
| PC-HQ → PC-BR2, PC-BR2 → PC-HQ | |

Internet works everywhere, so routing and PAT are basically fine; the problem is the VPN. Start D1 with these lines.

**Task 2 — Underlay first.** Before touching crypto, prove the peers can reach each other on the public addresses:
`ping 198.51.100.1 source 203.0.113.1` and `ping 192.0.2.5 source 203.0.113.1` on HQ-R1. UDP 500 and ESP must not be
filtered (no ACLs exist here, but in real networks check them now). If this fails, no crypto command will help.

**Task 3 — Phase 1, peer by peer.** On HQ-R1 run `clear crypto isakmp`, generate traffic from PC-HQ to each branch,
and inspect `show crypto isakmp sa`. Interpret the state:

| State seen on the initiator | Meaning | Look at |
|---|---|---|
| No SA at all | Traffic never triggered IKE (crypto map / crypto ACL / NAT) or no peer configured | Task 5–6 |
| `MM_NO_STATE` | Policy proposal not accepted | `show crypto isakmp policy` on both peers |
| `MM_KEY_EXCH` | DH done, authentication failed | Pre-shared key or its peer address |
| `QM_IDLE` | Phase 1 complete | Move to phase 2 |

Use `show crypto isakmp policy`, `show running-config | include isakmp key` on both ends of each tunnel, and
`debug crypto isakmp` on the responder (`undebug all` afterwards). Fix the phase 1 faults you find, one per change,
logging each in D1.

**Task 4 — Phase 2.** With phase 1 at `QM_IDLE`, check `show crypto ipsec sa peer <address>`. No SA, or an SA with
zero counters, plus `IKMP_MODE_FAILURE` or "atts not acceptable" in the debug, points to the transform set, PFS or the
proxy identities (crypto ACLs). Compare `show crypto ipsec transform-set` and `show crypto map` on both peers.

**Task 5 — Traffic selection and NAT.** For a tunnel whose SAs exist, read the counters on **both** ends while
pinging:

- `encaps` rising on one side and `decaps` rising on the other: traffic flows that way.
- `decaps` rising on HQ but `encaps` stuck at 0 on HQ: HQ receives and decrypts, but its replies do not match the
  crypto ACL. On a router that also does PAT, check `show ip nat translations` — a translation for the branch
  destination proves that NAT changed the source **before** the crypto map compared it with the ACL.
- The fix is a `deny` for VPN traffic at the top of the NAT ACL (NAT exemption), not a change to the crypto ACL.

**Task 6 — Interface binding.** `show crypto map` lists `Interfaces using crypto map CMAP-WAN:`. A crypto map only
encrypts traffic **leaving** the interface it is applied to; it must be on the interface that holds the route to the
peer (`show ip route 203.0.113.1`).

**Task 7 — Regression test and evidence.** After the last fix, `clear crypto session` on HQ-R1, repeat the symptom
matrix from Task 1 and attach to D1: `show crypto isakmp sa`, `show crypto ipsec sa | include peer|encaps|decaps`,
`show ip nat translations` on HQ-R1. D1 must list five root causes, each with the evidence that proved it.

**Task 8 — Remote-access VPN design (deliverable D2).** Requirements from the sales director and security officer:

| # | Requirement |
|---|---|
| RA1 | 40 users on company laptops; Windows and macOS; some hotel networks block everything except TCP 443 and UDP 500/4500 |
| RA2 | Each user authenticates individually with MFA; leavers are disabled centrally |
| RA3 | Only CRM (10.0.10.50, TCP 443) and DNS at HQ are reachable through the VPN |
| RA4 | Internet traffic from home must not hair-pin through HQ (bandwidth), but company DNS must work |
| RA5 | The VPN must work when the user is behind home NAT |
| RA6 | Logins and assigned addresses must be logged for 12 months |

Your design must specify, with a reason for each: VPN type and client (for example Cisco Secure Client with IKEv2 or
TLS/DTLS, or a native IKEv2 client), head-end placement and public address, user authentication (RADIUS to an identity
source plus MFA), address pool (pick one that does not overlap HQ, branches or typical home ranges such as
192.168.0.0/24 and 192.168.1.0/24), split-tunnel list, filtering, NAT traversal, and logging. Check it against the
reference criteria in section 10, then answer: which three properties make this design "remote access" rather than
"site-to-site"?

## 9. Verification

| # | Command / check | Expected after the repair | Proves |
|---|---|---|---|
| 1 | HQ-R1 `show crypto isakmp sa` | Two SAs (198.51.100.1 and 192.0.2.5), `QM_IDLE`, `ACTIVE` | Phase 1 to both spokes |
| 2 | HQ-R1 `show crypto ipsec sa peer 192.0.2.5` | `#pkts encaps` and `#pkts decaps` both rising; transform `esp-256-aes esp-sha256-hmac` | Phase 2 + traffic both ways |
| 3 | BR1-R1 `show crypto isakmp policy` | Group 14 (2048-bit) matches HQ | Fault fixed |
| 4 | HQ-R1 `show running-config \| include isakmp key` | Key for 198.51.100.1 and for 192.0.2.5 | Fault fixed |
| 5 | BR2-R1 `show crypto map` | Transform set TS-AES256-SHA256, interface Gi0/1 | Two faults fixed |
| 6 | HQ-R1 `show ip nat translations` during PC-HQ → PC-BR2 and PC-HQ → 192.0.2.1 | Translation only for 192.0.2.1 | NAT exemption |
| 7 | Symptom matrix from Task 1 | Every cell succeeds | End-to-end |
| 8 | D1 and D2 | Five root causes with evidence; design meets RA1–RA6 | Method and design |

## 10. Expected Output

Representative output after the repair; IDs, SPIs and counters will differ.

```text
HQ-R1# show crypto isakmp sa
IPv4 Crypto ISAKMP SA
dst             src             state          conn-id status
198.51.100.1    203.0.113.1     QM_IDLE           1003 ACTIVE
192.0.2.5       203.0.113.1     QM_IDLE           1004 ACTIVE
```

```text
HQ-R1# show crypto ipsec sa peer 192.0.2.5 | include ident|peer|encaps|decaps
   local  ident (addr/mask/prot/port): (10.0.10.0/255.255.255.0/0/0)
   remote ident (addr/mask/prot/port): (10.2.10.0/255.255.255.0/0/0)
   current_peer 192.0.2.5 port 500
    #pkts encaps: 15, #pkts encrypt: 15, #pkts digest: 15
    #pkts decaps: 15, #pkts decrypt: 15, #pkts verify: 15
```

Representative **before** output for the NAT fault (encaps stuck while decaps rise):

```text
HQ-R1# show crypto ipsec sa peer 192.0.2.5 | include encaps|decaps
    #pkts encaps: 0, #pkts encrypt: 0, #pkts digest: 0
    #pkts decaps: 12, #pkts decrypt: 12, #pkts verify: 12
HQ-R1# show ip nat translations
Pro Inside global         Inside local          Outside local         Outside global
icmp 203.0.113.1:3        10.0.10.10:3          10.2.10.10:3          10.2.10.10:3
```

**D2 reference criteria** (your design may differ if it is justified):

| Item | Reference choice | Why |
|---|---|---|
| Client / protocol | Cisco Secure Client (or native client) with IKEv2/IPsec, fallback TLS 443 / DTLS | RA1: works where only 443 is open |
| Head end | HQ edge firewall or router on a public address, separate from the site-to-site hub if possible | Capacity and failure isolation |
| Authentication | RADIUS to the directory + MFA (TOTP or push); certificate on company laptops as a second factor/device check | RA2; individual accounts, central disable |
| Address pool | For example 10.0.200.0/24 — not used at HQ/branches, not a common home range | Avoid overlap and routing conflicts |
| Split tunnel | Include only 10.0.10.50/32 and the HQ DNS server; split-DNS for the company domain | RA3, RA4 |
| Filtering | Per-group ACL: permit TCP 443 to 10.0.10.50, UDP/TCP 53 to DNS, deny the rest | RA3, least privilege |
| NAT traversal | IKEv2 NAT-T: ESP encapsulated in UDP 4500 when NAT is detected | RA5 |
| Logging | RADIUS accounting (start/stop, framed IP) and head-end syslog to a central collector, 12-month retention | RA6 |

Remote access vs site-to-site: (1) one endpoint is a single user device running a client, not a gateway; (2) the user
authenticates individually and receives an inner address from a pool; (3) the tunnel is on demand and per user, not a
permanent network-to-network tunnel.

## 11. Troubleshooting Scenarios

Five faults are in the initial configs. Diagnose them with Tasks 2–6 before reading this section.

**Fault 1 — BR1 ISAKMP policy uses DH group 2** (BR1-R1)

- *Symptom:* HQ ↔ BR1 down; HQ shows `MM_NO_STATE` for 198.51.100.1.
- *Diagnose:* `debug crypto isakmp` on BR1-R1 reports the HQ proposal as not acceptable (`atts are not acceptable`);
  `show crypto isakmp policy` shows group 2 (1024-bit) on BR1 versus 14 on HQ.
- *Fix:* `crypto isakmp policy 10` → `group 14`. Group 2 is also too weak by current guidance.

**Fault 2 — HQ has the pre-shared key under the wrong peer address** (HQ-R1)

- *Symptom:* HQ ↔ BR2 phase 1 never completes; BR2 logs that the peer is not authenticated.
- *Diagnose:* `show running-config | include isakmp key` on HQ-R1 shows `address 192.0.2.6` (the ISP's address) instead of
  192.0.2.5; `debug crypto isakmp` on HQ-R1 reports no pre-shared key for 192.0.2.5.
- *Fix:* `no crypto isakmp key … address 192.0.2.6`, `crypto isakmp key … address 192.0.2.5`.

**Fault 3 — BR2 transform set does not match** (BR2-R1)

- *Symptom:* phase 1 `QM_IDLE`, no IPsec SAs; `%CRYPTO-6-IKMP_MODE_FAILURE: Processing of Quick mode failed`.
- *Diagnose:* `show crypto ipsec transform-set` on BR2-R1: `esp-aes esp-sha-hmac` (AES-128/SHA-1) versus AES-256/SHA-256 on HQ.
- *Fix:* create `TS-AES256-SHA256 esp-aes 256 esp-sha256-hmac` and reference it in the crypto map.

**Fault 4 — BR2 crypto map on the LAN interface** (BR2-R1)

- *Symptom:* PC-BR2 traffic to HQ leaves Gi0/1 unencrypted and is dropped by the ISP; BR2 never initiates IKE.
- *Diagnose:* `show crypto map` on BR2-R1 lists `Interfaces using crypto map CMAP-WAN: GigabitEthernet0/0`;
  `show ip route 203.0.113.1` exits via Gi0/1.
- *Fix:* `interface Gi0/0` → `no crypto map CMAP-WAN`; `interface Gi0/1` → `crypto map CMAP-WAN`.

**Fault 5 — HQ NAT ACL does not exempt BR2 traffic** (HQ-R1)

- *Symptom:* after Faults 2–4 are fixed, BR2 → HQ packets are decrypted at HQ (decaps rise) but replies never return
  (encaps 0); `show ip nat translations` shows 10.0.10.10 translated toward 10.2.10.10.
- *Root cause:* on the outside interface NAT is applied before the crypto map ACL check, so the translated source
  203.0.113.1 no longer matches `VPN-BR2`.
- *Fix:* `ip access-list extended NAT-INSIDE` → `20 deny ip 10.0.10.0 0.0.0.255 10.2.10.0 0.0.0.255`, then
  `clear ip nat translation *`.

## 12. Final Solution

| Fault | Device | Layer | Fix |
|---|---|---|---|
| 1 | BR1-R1 | IKE phase 1 policy | DH group 14 |
| 2 | HQ-R1 | IKE phase 1 authentication | Key bound to 192.0.2.5 |
| 3 | BR2-R1 | IKE phase 2 | Matching transform set |
| 4 | BR2-R1 | Interface binding | Crypto map on Gi0/1 |
| 5 | HQ-R1 | NAT / traffic selection | NAT exemption for 10.2.10.0/24 |

Final configs: [HQ-R1](configs/final/HQ-R1.cfg) · [ISP](configs/final/ISP.cfg) · [BR1-R1](configs/final/BR1-R1.cfg) ·
[BR2-R1](configs/final/BR2-R1.cfg).

## 13. Lessons Learned

- Troubleshoot IPsec bottom-up: public reachability, phase 1 (policy, then key), phase 2 (transform set, PFS, proxy
  identities), traffic selection (crypto ACL and NAT), interface binding.
- The ISAKMP state tells you the failing step: `MM_NO_STATE` = proposal, `MM_KEY_EXCH` = authentication.
- `encaps`/`decaps` counters on both ends show which direction is broken.
- With PAT on the same interface, every VPN prefix needs a NAT exemption; adding a branch means touching the NAT ACL too.
- Remote access is per user (client, individual MFA login, inner address pool, split tunnel); site-to-site is per network.

> **ملاحظة:** إذا ارتفع عداد decaps وبقي encaps صفراً على الراوتر الرئيسي، فالمشكلة غالباً في NAT الذي يغيّر عنوان المصدر قبل مقارنته بـ crypto ACL.

### References

- Cisco — Security for VPNs with IPsec Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_conn_vpnips/configuration/xe-16/sec-sec-for-vpns-w-ipsec-xe-16-book.html>
- Cisco — IPsec troubleshooting: understanding and using debug commands: <https://www.cisco.com/c/en/us/support/docs/security-vpn/ipsec-negotiation-ike-protocols/5409-ipsec-debug-00.html>
- RFC 3948 — UDP Encapsulation of IPsec ESP Packets (NAT traversal): <https://www.rfc-editor.org/rfc/rfc3948>
- RFC 7296 — IKEv2: <https://www.rfc-editor.org/rfc/rfc7296>

## 14. Cleanup and Reset

1. **Stop debugs:** `undebug all` on every router; `clear crypto session`, `clear ip nat translation *`.
2. **Repeat the exercise:** reload the routers without saving and paste the files from `configs/initial/` again
   (`configure replace` is not used, because the initial files are not complete running configurations).
3. **Full reset:** `write erase` and `reload` without saving on HQ-R1, ISP, BR1-R1 and BR2-R1.
4. **Documents:** D1 and D2 contain only lab addresses; delete them or keep them outside the repository.
5. **Emulator project:** delete the GNS3 project or Stop → Wipe → Delete the CML lab.
