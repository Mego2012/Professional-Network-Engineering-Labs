# Lab 14-05 — Site-to-Site IPsec VPN with a Crypto Map (IKEv1, Pre-Shared Key)

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-14-05-site-to-site-ipsec-crypto-map` |
| Track / Module | CCNA — [14 Network Security Fundamentals](../../README.md) |
| Level | 1 Fundamentals — build and observe one policy-based IPsec tunnel |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 with the crypto feature set (CML reference image; CML-Free uses IOL-XE), VPCS or Alpine hosts, Wireshark (free); 5 nodes, fits CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 5.5 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Explain, and then observe on the wire, the two phases of an IPsec VPN: **IKE phase 1** (ISAKMP SA, peer
  authentication with a pre-shared key, Diffie-Hellman) and **IKE phase 2** (IPsec SAs that protect user traffic).
- Configure a **policy-based** site-to-site VPN on two IOS routers: ISAKMP policy, pre-shared key, transform set,
  crypto ACL ("interesting traffic"), crypto map applied to the WAN interface.
- Prove with `show crypto isakmp sa`, `show crypto ipsec sa` and a Wireshark capture that LAN traffic between the
  sites is encrypted in **ESP tunnel mode** and that the provider never sees the private addresses.
- Distinguish site-to-site from remote-access VPNs by classifying real requirements.

## 2. Scenario

A company has a head office (HQ, 10.0.10.0/24) and a new branch (BR1, 10.1.10.0/24). Both have a plain Internet
connection from the same provider. A leased line is too expensive, so the sites will be joined with an IPsec VPN
over the Internet. The provider routes only the public addresses; it will never carry 10.x traffic in clear text,
so if the VPN is down the sites simply cannot talk — which makes the lab easy to verify.

Security requirements from the security officer:

| # | Requirement |
|---|---|
| S1 | AES-256 for confidentiality, SHA-256 HMAC for integrity, DH group 14 or stronger |
| S2 | Peers authenticate with a pre-shared key that is stored only on the routers (lab placeholder in the repository) |
| S3 | Only HQ LAN ↔ BR1 LAN traffic is encrypted; nothing else is sent into the tunnel |
| S4 | Phase 2 keys are renewed hourly and use Perfect Forward Secrecy |

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| HQ-R1 | HQ edge router, VPN peer | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| BR1-R1 | Branch edge router, VPN peer | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| ISP | Simulated Internet provider | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| PC-HQ | HQ host 10.0.10.10 | VPCS or Alpine Linux | 1 |
| PC-BR1 | Branch host 10.1.10.10 | VPCS or Alpine Linux | 1 |

> **Requirements and licensing:** IOSv is a Cisco CML reference platform image (CML Personal/Enterprise; GNS3 and
> EVE-NG need a legally obtained copy) and includes the crypto commands used here; CML-Free substitutes IOL-XE and the
> 5 nodes fit its limit. Wireshark, VPCS and Alpine are free. GNS3 starts Wireshark with right-click on a link →
> **Start capture**; CML offers packet capture on a link in its UI (download the PCAP). **Packet Tracer** supports
> `crypto isakmp`/`crypto map` on ISR routers, but not SHA-256 or group 14 on every version and it has no real packet
> capture — use the emulator.

## 4. Topology

```mermaid
flowchart LR
    PCHQ["PC-HQ<br/>10.0.10.10/24"] -- "10.0.10.0/24" --- HQ["HQ-R1<br/>Gi0/0 10.0.10.1<br/>Gi0/1 203.0.113.1/30<br/>crypto map CMAP-WAN"]
    HQ -- "Gi0/1 — 203.0.113.0/30 — Gi0/0" --- ISP["ISP<br/>Lo0 192.0.2.1/32<br/>no route to 10.0.0.0/8"]
    ISP -- "Gi0/1 — 198.51.100.0/30 — Gi0/1" --- BR["BR1-R1<br/>Gi0/1 198.51.100.1/30<br/>Gi0/0 10.1.10.1<br/>crypto map CMAP-WAN"]
    BR -- "10.1.10.0/24" --- PCBR["PC-BR1<br/>10.1.10.10/24"]
    HQ -. "IPsec ESP tunnel 203.0.113.1 ⇄ 198.51.100.1" .- BR
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| HQ-R1 | Gi0/0 | 10.0.10.1/24 | — | HQ LAN |
| HQ-R1 | Gi0/1 | 203.0.113.1/30 | 203.0.113.2 (default route) | WAN, crypto map, VPN peer address |
| ISP | Gi0/0 | 203.0.113.2/30 | — | To HQ |
| ISP | Gi0/1 | 198.51.100.2/30 | — | To BR1 |
| ISP | Loopback0 | 192.0.2.1/32 | — | Simulated Internet host |
| BR1-R1 | Gi0/1 | 198.51.100.1/30 | 198.51.100.2 (default route) | WAN, crypto map, VPN peer address |
| BR1-R1 | Gi0/0 | 10.1.10.1/24 | — | Branch LAN |
| PC-HQ | eth0 | 10.0.10.10/24 | 10.0.10.1 | — |
| PC-BR1 | eth0 | 10.1.10.10/24 | 10.1.10.1 | — |

## 6. VLAN Table

Not applicable — every link is a routed point-to-point or single-LAN segment; there is no switch and no VLAN tagging.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| HQ-R1 | [configs/final/HQ-R1.cfg](configs/final/HQ-R1.cfg) |
| BR1-R1 | [configs/final/BR1-R1.cfg](configs/final/BR1-R1.cfg) |
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Underlay and proof that the sites cannot talk in clear text.** Apply interfaces and default routes from
the final configs, but **no** `crypto` lines yet. Configure the PCs (VPCS: `ip 10.0.10.10/24 10.0.10.1`). Then:

1. HQ-R1 `ping 198.51.100.1 source 203.0.113.1` — succeeds (public addresses are routed).
2. PC-HQ `ping 10.1.10.10` — fails. ISP `show ip route` has no 10.x route, so it drops the packet (HQ-R1 may
   receive `U` unreachables). This is the expected behaviour without a VPN.

**Task 2 — Phase 1: ISAKMP policy and peer key (both routers).**

```text
crypto isakmp policy 10
 encryption aes 256
 hash sha256
 authentication pre-share
 group 14
 lifetime 86400
crypto isakmp key CHANGE_ME_LAB_ONLY address 198.51.100.1
crypto isakmp keepalive 10 3
```

On BR1-R1 the key points to `203.0.113.1`. Replace `CHANGE_ME_LAB_ONLY` with the same lab key on both routers.
Phase 1 builds one bidirectional **ISAKMP SA** that protects the negotiation itself: the peers agree on the policy,
run Diffie-Hellman group 14 (2048-bit) to derive keys, and prove their identity with the pre-shared key. `keepalive`
enables Dead Peer Detection so a failed peer is noticed in about 30 seconds.

**Task 3 — Phase 2: transform set and interesting traffic.**

```text
crypto ipsec transform-set TS-AES256-SHA256 esp-aes 256 esp-sha256-hmac
 mode tunnel
ip access-list extended VPN-TRAFFIC
 permit ip 10.0.10.0 0.0.0.255 10.1.10.0 0.0.0.255
```

- The transform set selects **ESP** (IP protocol 50) with AES-256 encryption and SHA-256 authentication. ESP is used
  instead of AH because AH provides no confidentiality.
- **Tunnel mode** encrypts the whole original packet (inner header 10.0.10.10 → 10.1.10.10) and adds a new outer
  header between the peers. Transport mode would protect only the payload and keep the original header — useful
  only when the traffic is between the two peers themselves, never for LAN-to-LAN.
- The crypto ACL defines what is encrypted: `permit` = encrypt, no match = forward in clear. BR1-R1 uses the
  **mirror image** (`permit ip 10.1.10.0 0.0.0.255 10.0.10.0 0.0.0.255`).

**Task 4 — Crypto map, applied to the WAN interface.**

```text
crypto map CMAP-WAN 10 ipsec-isakmp
 description Site-to-site tunnel to BR1-R1
 set peer 198.51.100.1
 set transform-set TS-AES256-SHA256
 set pfs group14
 set security-association lifetime seconds 3600
 match address VPN-TRAFFIC
interface GigabitEthernet0/1
 crypto map CMAP-WAN
```

The crypto map ties peer, transform set and ACL together. `set pfs group14` runs a fresh DH exchange for every phase 2
rekey (requirement S4), so a stolen phase 1 key does not reveal later traffic. The router logs
`%CRYPTO-6-ISAKMP_ON_OFF: ISAKMP is ON` when the map is applied.

**Task 5 — Start a capture, then bring the tunnel up.** Start Wireshark on the HQ-R1 ↔ ISP link. On HQ-R1 run
`clear crypto session` (if anything exists), then from PC-HQ `ping 10.1.10.10` (VPCS: `ping 10.1.10.10 -c 10`).
The first one or two echoes are normally lost while IKE negotiates; the rest succeed.

**Task 6 — Read the capture (deliverable: annotated capture notes).** Apply the display filter `isakmp || esp` and
answer:

1. How many ISAKMP packets are in phase 1 (Main Mode) and how many in phase 2 (Quick Mode)? Which UDP port is used?
2. From which packet onward is the ISAKMP payload encrypted?
3. What are the source and destination IP addresses of the ESP packets? Can you see 10.0.10.10 anywhere in them?
4. Write down one SPI in each direction and compare it with `show crypto ipsec sa` on HQ-R1.
5. Apply `icmp` as the filter. Why are there zero matches on this link while the pings succeed?

**Task 7 — Verify on both peers.** Run the section 9 commands. Then send traffic that is **not** in the crypto ACL —
HQ-R1 `ping 192.0.2.1 source 203.0.113.1` — and confirm that the `#pkts encaps` counter does not change and the ping
appears in Wireshark as plain ICMP (requirement S3).

**Task 8 — Site-to-site or remote access? (deliverable: classification table).** Classify each requirement and
name the VPN type, the endpoints and the client software (if any):

| # | Requirement |
|---|---|
| a | 30 sales staff need e-mail and CRM from hotels and home |
| b | A new warehouse with 12 PCs and a printer must reach the HQ ERP server permanently |
| c | An external auditor needs read-only access to one file server for two weeks |
| d | Two data centres replicate databases continuously |
| e | A help-desk technician supports users from home every night |

Site-to-site: two gateways, users need no client, tunnel carries whole subnets, usually always on. Remote access:
one user device runs a VPN client (IPsec IKEv2 or TLS/SSL, for example Cisco Secure Client) or a browser (clientless),
the gateway assigns an inner address, and the user authenticates individually (ideally with MFA). Check your answers
against section 10.

## 9. Verification

| # | Command | Expected | Proves |
|---|---|---|---|
| 1 | HQ-R1 `show crypto isakmp sa` | One SA to 198.51.100.1, state `QM_IDLE`, status `ACTIVE` | Phase 1 complete |
| 2 | HQ-R1 `show crypto ipsec sa` | local/remote ident 10.0.10.0/24 ↔ 10.1.10.0/24, `#pkts encaps`/`decaps` increasing, `in use settings ={Tunnel, }`, transform `esp-256-aes esp-sha256-hmac` | Phase 2 SAs, tunnel mode, S1 |
| 3 | HQ-R1 `show crypto session detail` | `Session status: UP-ACTIVE`, IKEv1 SA and IPsec flow `permit ip 10.0.10.0/255.255.255.0 10.1.10.0/255.255.255.0` | S3 |
| 4 | HQ-R1 `show crypto map` | Peer 198.51.100.1, ACL VPN-TRAFFIC, PFS group14, lifetime 3600 s, interface Gi0/1 | Configuration bound to the interface |
| 5 | PC-HQ `ping 10.1.10.10` | Replies | End-to-end through the tunnel |
| 6 | ISP `show ip route` | Only 203.0.113.0/30, 198.51.100.0/30, 192.0.2.1/32 | ISP never learns private routes |
| 7 | Wireshark on HQ-R1 ↔ ISP | ISAKMP UDP 500, then ESP 203.0.113.1 ⇄ 198.51.100.1; no ICMP from 10.x | Confidentiality on the wire |
| 8 | HQ-R1 `ping 192.0.2.1 source 203.0.113.1` | Succeeds, encaps counter unchanged | Only interesting traffic is encrypted |

## 10. Expected Output

Representative output; SPIs, counters and connection IDs will differ.

```text
HQ-R1# show crypto isakmp sa
IPv4 Crypto ISAKMP SA
dst             src             state          conn-id status
198.51.100.1    203.0.113.1     QM_IDLE           1001 ACTIVE
```

```text
HQ-R1# show crypto ipsec sa

interface: GigabitEthernet0/1
    Crypto map tag: CMAP-WAN, local addr 203.0.113.1

   protected vrf: (none)
   local  ident (addr/mask/prot/port): (10.0.10.0/255.255.255.0/0/0)
   remote ident (addr/mask/prot/port): (10.1.10.0/255.255.255.0/0/0)
   current_peer 198.51.100.1 port 500
     PERMIT, flags={origin_is_acl,}
    #pkts encaps: 9, #pkts encrypt: 9, #pkts digest: 9
    #pkts decaps: 9, #pkts decrypt: 9, #pkts verify: 9

     local crypto endpt.: 203.0.113.1, remote crypto endpt.: 198.51.100.1
     current outbound spi: 0x8C2D41F7(2351776247)
     PFS (Y/N): Y, DH group: group14

     inbound esp sas:
      spi: 0x3E1A90B2(1041928370)
        transform: esp-256-aes esp-sha256-hmac ,
        in use settings ={Tunnel, }
        sa timing: remaining key lifetime (k/sec): (4608000/3542)
```

```text
Wireshark summary (filter: isakmp || esp)
No.  Source         Destination    Protocol  Info
1    203.0.113.1    198.51.100.1   ISAKMP    Identity Protection (Main Mode)
...  (6 Main Mode packets, from packet 5 on the payload is encrypted)
7    203.0.113.1    198.51.100.1   ISAKMP    Quick Mode
...  (3 Quick Mode packets)
10   203.0.113.1    198.51.100.1   ESP       ESP (SPI=0x8c2d41f7)
11   198.51.100.1   203.0.113.1    ESP       ESP (SPI=0x3e1a90b2)
```

**Task 6 answers:** 6 Main Mode + 3 Quick Mode, UDP 500 (UDP 4500 would appear only with NAT traversal);
Main Mode messages 5–6 and all Quick Mode messages are encrypted; ESP outer addresses are the peers' public
addresses only; ICMP is invisible because it is inside the encrypted ESP payload.

**Task 8 answers:** a remote access (client VPN, per-user MFA); b site-to-site (always-on, whole subnet);
c remote access, restricted by group policy/ACL to one server and an expiry date; d site-to-site (gateway to
gateway, high throughput); e remote access.

## 11. Troubleshooting Scenarios

**Fault A — Pre-shared key mismatch**

- *Break it:* on BR1-R1 replace the `crypto isakmp key` with a different lab value.
- *Symptoms:* pings fail; `show crypto isakmp sa` shows `MM_KEY_EXCH` or `MM_NO_STATE` and never reaches `QM_IDLE`.
- *Diagnose:* `debug crypto isakmp` on HQ-R1 shows `%CRYPTO-4-IKMP_BAD_MESSAGE: IKE message from 198.51.100.1 failed its sanity check or is malformed` — the decrypted Main Mode 5/6 message is garbage because the keys differ.
- *Fix:* configure the same key on both peers, then `clear crypto isakmp` and `clear crypto sa`.

**Fault B — Crypto ACLs are not mirror images**

- *Break it:* on BR1-R1 change the ACL to `permit ip 10.1.10.0 0.0.0.255 10.0.0.0 0.0.255.255`.
- *Symptoms:* phase 1 is up (`QM_IDLE`), but phase 2 does not form; pings fail.
- *Diagnose:* `debug crypto ipsec` / `debug crypto isakmp` show the Quick Mode proxy identities being rejected
  (for example `proxy identities not supported` or `IPSec policy invalidated proposal with error 32`; wording varies by release); `show crypto ipsec sa` on BR1-R1 lists remote ident 10.0.0.0/16.
- *Fix:* make each ACL the exact mirror of the other.

**Fault C — Crypto map not on the outgoing interface**

- *Break it:* on HQ-R1 `interface Gi0/1`, `no crypto map CMAP-WAN`.
- *Symptoms:* no ISAKMP packets in Wireshark; pings from PC-HQ are sent in clear to the ISP and dropped there.
- *Diagnose:* `show crypto map` shows `Interfaces using crypto map CMAP-WAN:` with nothing listed; `show ip route 10.1.10.10` points to Gi0/1.
- *Fix:* apply the crypto map to the interface the traffic leaves through.

**Fault D — Transform-set mismatch**

- *Break it:* on BR1-R1 create `crypto ipsec transform-set TS-AES128 esp-aes esp-sha-hmac` and `set transform-set TS-AES128` in the map.
- *Symptoms:* phase 1 up, no IPsec SAs; HQ-R1 logs `%CRYPTO-6-IKMP_MODE_FAILURE: Processing of Quick mode failed with peer at 198.51.100.1`.
- *Fix:* both peers need at least one common transform set.

## 12. Final Solution

| Parameter | HQ-R1 | BR1-R1 |
|---|---|---|
| ISAKMP policy 10 | AES-256, SHA-256, pre-share, group 14, 86400 s | same |
| Peer / key | 198.51.100.1 / lab key | 203.0.113.1 / same lab key |
| Transform set | `TS-AES256-SHA256` esp-aes 256 esp-sha256-hmac, tunnel | same |
| Crypto ACL | 10.0.10.0/24 → 10.1.10.0/24 | 10.1.10.0/24 → 10.0.10.0/24 |
| Crypto map | CMAP-WAN 10, PFS group14, 3600 s, on Gi0/1 | same |

Configs: [HQ-R1](configs/final/HQ-R1.cfg) · [BR1-R1](configs/final/BR1-R1.cfg) · [ISP](configs/final/ISP.cfg).

## 13. Lessons Learned

- IPsec = IKE (key exchange and peer authentication) + ESP (encryption and integrity of data). Phase 1 protects the
  negotiation; phase 2 protects user traffic.
- A policy-based VPN encrypts what the crypto ACL permits; the ACLs on the two peers must be mirror images.
- Tunnel mode hides the inner addresses — the provider sees only the two public peer addresses and ESP.
- Crypto maps do not support routing protocols or multicast through the tunnel; Lab 14-06 replaces them with a
  route-based **virtual tunnel interface** (VTI).
- Site-to-site joins networks without client software; remote access protects one user device and authenticates the
  user individually.

> **ملاحظة:** في وضع Tunnel يُشفَّر الحزمة الأصلية بالكامل ويُضاف رأس IP جديد بعناوين الراوترين العامة، لذلك لا يرى مزوّد الخدمة عناوين 10.x أبداً.

### References

- Cisco — Security for VPNs with IPsec Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_conn_vpnips/configuration/xe-16/sec-sec-for-vpns-w-ipsec-xe-16-book.html>
- RFC 4301 — Security Architecture for the Internet Protocol: <https://www.rfc-editor.org/rfc/rfc4301>
- RFC 4303 — IP Encapsulating Security Payload (ESP): <https://www.rfc-editor.org/rfc/rfc4303>
- RFC 2409 — The Internet Key Exchange (IKEv1): <https://www.rfc-editor.org/rfc/rfc2409>

## 14. Cleanup and Reset

1. **Tear down the VPN** on both routers: `interface Gi0/1` → `no crypto map CMAP-WAN`; then `no crypto map CMAP-WAN 10`,
   `no crypto ipsec transform-set TS-AES256-SHA256`, `no crypto isakmp key CHANGE_ME_LAB_ONLY address <peer>`,
   `no crypto isakmp policy 10`, `no ip access-list extended VPN-TRAFFIC`; finally `clear crypto session`.
2. **Full reset:** `write erase` and `reload` without saving on HQ-R1, BR1-R1 and ISP.
3. **Captures:** delete the PCAP files from the GNS3 project folder or your downloads; they contain only lab addresses
   but should not be mixed up with real captures.
4. **Emulator project:** delete the GNS3 project or Stop → Wipe → Delete the CML lab.
