# Lab 01-05 — DMVPN Phase 3 with IKEv2 and NAT-T: Five Injected Faults

| Item | Value |
|---|---|
| Lab ID | `scor-lab-01-05-dmvpn-phase3-ikev2-nat-t` |
| Track / Module | Security — CCNP Security SCOR — [01 Security Concepts](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | GNS3, CML (4 nodes, fits CML-Free), EVE-NG |
| Requirements | Cisco IOSv 15.9 (CML reference image) or IOL in CML-Free; free path FRRouting nhrpd + strongSwan |
| Exam mapping | Cisco 350-701 SCOR v2.0 — 1.5, 1.6 |
| Validation status | Static review — configurations not executed on an emulator; output is representative |

> Related theory: [ENARSI 07 — VPN Technologies](../../../../../ccnp-enterprise/enarsi/07-vpn-technologies/README.md)
> covers DMVPN routing in depth; this lab concentrates on the security layer (IKEv2, IPsec, NAT-T) and troubleshooting.

## 1. Objective

- Explain the DMVPN building blocks: mGRE, NHRP registration/resolution, phase 3 redirect + shortcut, routing
  over the tunnel, and IPsec **transport mode** protection with a wildcard IKEv2 keyring.
- Troubleshoot layer by layer: underlay → IKEv2 → IPsec child SA → GRE/NHRP → routing → shortcut.
- Recognise NAT-T: IKE moves from UDP 500 to UDP 4500 when NAT is detected and ESP is then UDP-encapsulated.

## 2. Scenario

A partner configured *corp.example.com*'s DMVPN while the network team was on leave. Ticket: *"BR1 has no tunnel,
BR2 shows the tunnel up for a few seconds then nothing, and BR1-to-BR2 traffic (when it worked in the old network)
went straight between branches — now the voice team says it hairpins through HQ."* Fix it without redesigning.

## 3. Required Devices

| Device | Image | Role |
|---|---|---|
| HQ-R1 | IOSv 15.9 | DMVPN hub and NHRP server (NHS), EIGRP summary 10.0.0.0/8 to spokes |
| BR1-R1 | IOSv 15.9 | Spoke with a public address |
| BR2-R1 | IOSv 15.9 | Spoke behind the ISP's static NAT |
| ISP | IOSv 15.9 | Internet, static NAT 172.16.2.2 ↔ 198.51.100.6, customer edge filter `FROM-BR2` |

If your IOSv build rejects `encryption aes-gcm-256` in the IKEv2 proposal, use `encryption aes-cbc-256` and
`integrity sha256` on **all** routers (and keep `prf sha384`).

## 4. Topology

```mermaid
flowchart TB
    HQ["HQ-R1 hub/NHS<br/>G0/0 203.0.113.2/30<br/>Tu100 10.255.1.1<br/>LAN G0/1 10.0.10.1/24"]
    ISP["ISP<br/>G0/0 203.0.113.1 · G0/1 198.51.100.1 · G0/2 172.16.2.1<br/>static NAT 172.16.2.2 ↔ 198.51.100.6"]
    B1["BR1-R1<br/>G0/0 198.51.100.2/30<br/>Tu100 10.255.1.11<br/>LAN 10.1.10.1/24"]
    B2["BR2-R1<br/>G0/0 172.16.2.2/30 (NAT)<br/>Tu100 10.255.1.12<br/>LAN 10.2.10.1/24"]
    HQ ---|"G0/0 – G0/0"| ISP
    ISP ---|"G0/1 – G0/0"| B1
    ISP ---|"G0/2 – G0/0"| B2
    HQ -. "mGRE + IPsec (UDP 500)" .- B1
    HQ -. "mGRE + IPsec (NAT-T UDP 4500)" .- B2
    B1 -. "phase 3 shortcut" .- B2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| HQ-R1 | GigabitEthernet0/0 / 0/1 / Tunnel100 | 203.0.113.2/30, 10.0.10.1/24, 10.255.1.1/24 | NBMA, LAN, overlay |
| BR1-R1 | GigabitEthernet0/0 / 0/1 / Tunnel100 | 198.51.100.2/30, 10.1.10.1/24, 10.255.1.11/24 | |
| BR2-R1 | GigabitEthernet0/0 / 0/1 / Tunnel100 | 172.16.2.2/30 (public 198.51.100.6), 10.2.10.1/24, 10.255.1.12/24 | |
| ISP | G0/0, G0/1, G0/2 | 203.0.113.1/30, 198.51.100.1/30, 172.16.2.1/30 | |

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| State | Files |
|---|---|
| Initial (five faults) | [configs/initial/](configs/initial/) — `HQ-R1.cfg`, `BR1-R1.cfg`, `BR2-R1.cfg`, `ISP.cfg` |
| Final | [configs/final/](configs/final/) — same names |

## 8. Implementation Steps

**Task 1 — Load the initial configs** on the four routers and wait two minutes.

**Task 2 — Work bottom-up.** Use this order on each spoke and the hub, and write down the first layer that fails:

| Layer | Command | Healthy result |
|---|---|---|
| Underlay | `ping 203.0.113.2 source GigabitEthernet0/0` | Success |
| IKEv2 | `show crypto ikev2 sa` | `READY` to each peer |
| IPsec | `show crypto ipsec sa \| include peer\|encaps\|decaps\|transform` | SPIs present, counters rising |
| Session | `show crypto session detail` | `UP-ACTIVE` |
| NHRP | `show dmvpn detail`, `show ip nhrp` | Spokes registered, state `UP` |
| Routing | `show ip eigrp neighbors`, `show ip route eigrp` | Hub neighbour, summary 10.0.0.0/8 |
| Shortcut | `traceroute 10.2.10.1 source 10.1.10.1` twice, `show ip route nhrp`, `show ip nhrp shortcut` | Second traceroute: one hop over the tunnel |

Useful debugs (one at a time, lab only): `debug crypto ikev2`, `debug crypto ipsec`, `debug nhrp packet`,
`debug tunnel` (GRE). On ISP: `show access-lists FROM-BR2` (look at the `deny … log` counter) and
`show ip nat translations`.

**Task 3 — Fix, re-verify, record.** For every fault record: symptom, the command that proved it, root cause,
the fix, and the layer. Keep changes minimal.

**Task 4 — NAT-T.** On HQ-R1 compare `show crypto ikev2 sa detailed` for both peers. Find `NAT-T is detected
outside` and the remote port 4500 for BR2. Explain why the hub, not BR2, sees BR2 at 198.51.100.6.

**Task 5 — Phase 3 behaviour.** After all fixes, clear NHRP on the spokes (`clear ip nhrp`), run the BR1→BR2
traceroute twice and explain the two outputs: first via the hub (hub sends an NHRP *redirect*), then direct (spoke
sends a resolution request and installs a shortcut route that overrides the summary).

## 9. Verification

| # | Success criterion (measurable) | Command |
|---|---|---|
| 1 | Hub shows **2** NHRP peers in state `UP` | `show dmvpn` on HQ-R1 |
| 2 | **2** IKEv2 SAs on each spoke after spoke-to-spoke traffic — on BR1: to 203.0.113.2 (hub) and 198.51.100.6 (BR2) | `show crypto ikev2 sa` |
| 3 | BR2's SA to the hub shows remote port **4500** and NAT-T detected | `show crypto ikev2 sa detailed` |
| 4 | Second `traceroute 10.2.10.1 source 10.1.10.1` from BR1 completes in **1 hop** (10.255.1.12) | traceroute |
| 5 | `FROM-BR2` deny counter stops increasing | `show access-lists FROM-BR2` |
| 6 | `ping 10.0.10.1 source 10.2.10.1 repeat 100` 100 % success | BR2-R1 |

## 10. Expected Output

Representative output after the fixes:

```text
HQ-R1# show dmvpn
Legend: Attrb --> S - Static, D - Dynamic, I - Incomplete
        N - NATed, L - Local, X - No Socket
        T1 - Route Installed, T2 - Nexthop-override
        C - CTS Capable, I2 - Temporary
==========================================================================
Interface: Tunnel100, IPv4 NHRP Details
Type:Hub, NHRP Peers:2,

 # Ent  Peer NBMA Addr Peer Tunnel Add State  UpDn Tm Attrb
 ----- --------------- --------------- ----- -------- -----
     1 198.51.100.2        10.255.1.11    UP 00:12:40     D
     1 198.51.100.6        10.255.1.12    UP 00:03:02    DN

HQ-R1# show crypto ikev2 sa detailed | include Tunnel-id|/4500|NAT-T
Tunnel-id Local                 Remote                fvrf/ivrf            Status
2         203.0.113.2/4500      198.51.100.6/4500     none/none            READY
      NAT-T is detected outside

BR1-R1# traceroute 10.2.10.1 source 10.1.10.1 numeric
  1 10.255.1.1 4 msec 3 msec 3 msec
  2 10.255.1.12 6 msec 5 msec 5 msec
BR1-R1# traceroute 10.2.10.1 source 10.1.10.1 numeric
  1 10.255.1.12 4 msec 3 msec 3 msec

BR1-R1# show ip route nhrp
H        10.2.10.0/24 [250/1] via 10.255.1.12, 00:00:41, Tunnel100

BR1-R1# show dmvpn | begin #
 # Ent  Peer NBMA Addr Peer Tunnel Add State  UpDn Tm Attrb
     1 203.0.113.2          10.255.1.1    UP 00:12:51     S
     1 198.51.100.6        10.255.1.12    UP 00:00:41   DT1
```

## 11. Troubleshooting Scenarios

Five faults are in `configs/initial/`. Symptoms as found:

| # | Where it shows | Symptom |
|---|---|---|
| T1 | BR1-R1 | `show crypto ikev2 sa` empty or repeatedly deleted; debug shows the child SA proposal rejected |
| T2 | BR1-R1 (after T1 is fixed) | IKEv2 and IPsec SAs up, encaps counter rises, hub decaps rises — but no NHRP registration and no EIGRP neighbour |
| T3 | BR2-R1 | No IKE packets reach the hub at all; `show dmvpn` on BR2 shows the NHS in state `NHRP` / no socket |
| T4 | BR2-R1 (after T3 is fixed) | IKE_SA_INIT succeeds, then the SA times out; ISP `FROM-BR2` deny counter increases |
| T5 | All spokes (after T1–T4) | Everything up, but BR1↔BR2 traffic always goes through 10.255.1.1 |

<details><summary>Answer key</summary>

| # | Root cause | Fix | Layer / lesson |
|---|---|---|---|
| T1 | BR1 transform set `esp-aes 256 esp-sha256-hmac`, hub and BR2 use `esp-gcm 256` — no common child-SA proposal (`NO_PROPOSAL_CHOSEN` in IKE_AUTH) | `crypto ipsec transform-set TS-DMVPN esp-gcm 256` + `mode transport` | IPsec phase 2 must match exactly |
| T2 | `tunnel key 200` on BR1 vs `100` on the hub: GRE packets with the wrong key are silently dropped after decryption | `tunnel key 100` | GRE: key must match on all mGRE members; the NHRP `network-id` is **local** and need not match |
| T3 | `ip nhrp nhs 10.255.1.1 nbma 203.0.113.12` — wrong NBMA (public) address of the hub | `nbma 203.0.113.2` | NHRP: the static NHS mapping is the only bootstrap a spoke has |
| T4 | ISP customer-edge ACL permits UDP 500 and ESP but not UDP 4500. Behind NAT, IKEv2 detects NAT in IKE_SA_INIT and switches to 4500 for IKE_AUTH and ESP-in-UDP | Add `permit udp host 172.16.2.2 any eq non500-isakmp` | NAT-T needs UDP 4500 end to end (RFC 3947/3948 behaviour, used by IKEv2 RFC 7296) |
| T5 | `ip nhrp redirect` missing on the hub, so spokes never receive a redirect and never build shortcuts (`ip nhrp shortcut` alone is not enough) | `ip nhrp redirect` on hub Tunnel100 | Phase 3 = hub redirect + spoke shortcut |

</details>

## 12. Final Solution

Load [configs/final/](configs/final/). The design: IKEv2 with a wildcard PSK keyring (move to certificates in
production — lab 01-07), IPsec transport mode (GRE already supplies the outer IP header, saving 20 bytes), `ip mtu
1400` and `ip tcp adjust-mss 1360` against fragmentation, EIGRP stub spokes and a hub summary, NHRP redirect +
shortcut for direct spoke-to-spoke paths.

## 13. Lessons Learned

- Troubleshoot DMVPN in layers and stop at the first layer that fails — most "DMVPN" faults are underlay, IKE or
  filter problems.
- A wildcard PSK keyring is convenient but means any device with the PSK can join the cloud; certificate
  authentication with a certificate map restricts membership.
- Customer and cloud firewalls must allow UDP 500, UDP 4500 **and** ESP (IP 50); behind NAT only the first two.
- Phase 3 keeps hub summaries small and still builds direct spoke-to-spoke paths.

## 14. Cleanup and Reset

Reset the four nodes in GNS3/CML (wipe the node or `write erase` + `reload`) or reload the `configs/initial` files to
repeat the lab. `undebug all` before you leave any router.
