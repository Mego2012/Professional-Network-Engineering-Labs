# Lab 04-08 — SASE Branch Onboarding: Dual IKEv2 Tunnels to SSE and a Five-Fault Rollout

| Item | Value |
|---|---|
| Lab ID | `scor-lab-04-08-sase-branch-ipsec-tunnel-multifault` |
| Track / Module | Security — CCNP Security SCOR — [04 Secure Service Edge](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 300 minutes |
| Platforms | GNS3, CML, EVE-NG (6 nodes, fits CML Free) |
| Requirements | Catalyst 8000V 17.x; IOSv 15.9; Ubuntu 24.04 with strongSwan, nftables, unbound, nginx (free); optional Cisco Secure Access trial |
| Exam mapping | CCNP Security SCOR 350-701 v2.0 — 4.1, 4.2, 4.3 |
| Validation status | Static review — IOS XE, strongSwan, nftables and unbound configs and the shell scripts (shellcheck) were checked, not run; output is representative |

## 1. Objective

- Explain how a branch joins SSE in a SASE design: **network tunnel** (IPsec IKEv2, route-based) from the branch
  edge/SD-WAN device to the provider's head-ends, with redundancy across two head-ends.
- Configure the Catalyst 8000V side exactly: IKEv2 proposal/policy/keyring/profile (local identity as e-mail ID), IPsec
  profile, two VTIs, underlay host routes, overlay default routes with failover, MTU and MSS.
- Apply Internet policy (DNS + cloud firewall) and private-application access to **tunnel** traffic, where identity is
  the tunnel, not the user.
- Troubleshoot a rollout with five faults across IKE, routing, filtering and MTU.

**Success criteria (measurable):** `show crypto ikev2 sa` lists two `READY` SAs; `show crypto ipsec sa | include pkts`
shows non-zero encaps **and** decaps on both tunnels; from BR-PC `curl -o /dev/null http://192.0.2.80/5mb.bin`
completes, `curl http://10.0.100.80:8080/` returns APP1, `dig @10.255.53.53 malware.example.net` returns NXDOMAIN;
with hub1 down (`swanctl --terminate --ike br1-hub1` and `ip addr del 198.51.100.100/24 dev eth0` on SSE-HUB) traffic
resumes over Tunnel2 within 40 s and `show ip route 0.0.0.0` points to Tunnel2.

## 2. Scenario

Corp's new branch BR1 has no local security stack. The SASE design sends all branch traffic to the SSE over two IPsec
tunnels (one per head-end); DNS policy, cloud firewall and private access are applied in the cloud. A partner
pre-staged BR1 and reports "tunnels never stay up, and when they do, downloads hang". Fix it before go-live.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| BR1 | Branch edge, IKEv2 VTIs | Catalyst 8000V 17.x | CML reference image | 1 |
| ISP | Internet | IOSv 15.9 | CML Free reference image | 1 |
| SSE-HUB | Two head-ends (.100/.101), cloud firewall, DNS policy, NAT | Ubuntu Server 24.04 + strongSwan + nftables + unbound | Yes | 1 |
| WEB-EXT | Internet site with a 5 MB file; drops ICMP unreachables | Ubuntu Server 24.04 | Yes | 1 |
| APP1 | Private application :8080 | Ubuntu Server 24.04 + nginx | Yes | 1 |
| BR-PC | Branch user | Ubuntu 24.04 container | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    PC["BR-PC 10.1.10.21"] ---|"Gi2 10.1.10.1/24"| BR1["BR1 C8000V<br/>Tu1 169.254.10.2 → .100<br/>Tu2 169.254.20.2 → .101"]
    BR1 ---|"Gi1 203.0.113.6/30"| ISP["ISP 203.0.113.5"]
    ISP ---|"Gi0/1 198.51.100.1/24"| HUB["SSE-HUB<br/>198.51.100.100 / .101<br/>xfrm1 169.254.10.1, xfrm2 169.254.20.1<br/>resolver 10.255.53.53"]
    ISP ---|"Gi0/2 192.0.2.1/24"| WEB["WEB-EXT 192.0.2.80"]
    HUB ---|"eth1 10.0.100.1/24"| APP["APP1 10.0.100.80:8080"]
    BR1 -. "IKEv2/IPsec Tunnel1 (primary)" .-> HUB
    BR1 -. "IKEv2/IPsec Tunnel2 (backup)" .-> HUB
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| BR1 | Gi1 | 203.0.113.6/30 | WAN, tunnel source |
| BR1 | Gi2 | 10.1.10.1/24 | USERS, DHCP |
| BR1 | Tunnel1 / Tunnel2 | 169.254.10.2/30 / 169.254.20.2/30 | VTIs to hub1 / hub2 |
| ISP | Gi0/0 / Gi0/1 / Gi0/2 | 203.0.113.5/30, 198.51.100.1/24, 192.0.2.1/24 | transit, NTP |
| SSE-HUB | eth0 | 198.51.100.100/24 + 198.51.100.101/24 | two head-end addresses |
| SSE-HUB | xfrm1 / xfrm2 / dummy53 / eth1 | 169.254.10.1/30, 169.254.20.1/30, 10.255.53.53/32, 10.0.100.1/24 | tunnels, resolver, DC |
| WEB-EXT | eth0 | 192.0.2.80/24 | Internet |
| APP1 | eth0 | 10.0.100.80/24 | private app |
| BR-PC | eth0 | 10.1.10.21/24 (DHCP) | user |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | BR1-USERS | 10.1.10.0/24 | 10.1.10.1 (BR1 Gi2) | BR-PC directly on Gi2 (untagged) |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/BR1.cfg](configs/initial/BR1.cfg), [configs/initial/ISP.cfg](configs/initial/ISP.cfg), [configs/initial/SSE-HUB-swanctl.conf](configs/initial/SSE-HUB-swanctl.conf) | Pre-staged state (hub side is correct) |
| [configs/final/BR1.cfg](configs/final/BR1.cfg) | Working branch |
| [configs/final/SSE-HUB-swanctl.conf](configs/final/SSE-HUB-swanctl.conf), [SSE-HUB-setup.sh](configs/final/SSE-HUB-setup.sh), [SSE-HUB-cdfw.nft](configs/final/SSE-HUB-cdfw.nft), [SSE-HUB-unbound.conf](configs/final/SSE-HUB-unbound.conf), [rpz.lab.example.zone](configs/final/rpz.lab.example.zone) | Head-ends, cloud firewall, DNS policy |
| [configs/final/WEB-EXT-setup.sh](configs/final/WEB-EXT-setup.sh) | Test file and ICMP filtering |

## 8. Implementation Steps

**Task 1 — Read the head-end contract.** From `SSE-HUB-swanctl.conf` write down what BR1 must match: IKE proposals
(AES-GCM-256, PRF SHA-256/384, ECP-256/384 = groups 19/20), ESP AES-GCM-256, remote ID **e-mail** type
`br1-tunnel@sse.example.com`, hub IDs `hub1/hub2.sse.example.com` (FQDN), PSK auth, DPD 10 s, traffic selectors
0.0.0.0/0. In Secure Access the same contract comes from the **network tunnel group** you create (Connect > Network
Connections > Network Tunnel Groups): it gives the tunnel ID (an e-mail-style IKE ID), the passphrase, the primary and
secondary data-centre head-end addresses, and lists the supported IKE/IPsec parameters; routing to the tunnel can be
static or BGP.

**Task 2 — Build the hub and the Internet.** Run `WEB-EXT-setup.sh` and `SSE-HUB-setup.sh` (after copying the files to
`/etc/swanctl/conf.d/`, `/etc/nftables.d/`, `/etc/unbound/unbound.conf.d/` and `/etc/unbound/`).

**Task 3 — Load the pre-staged BR1 and measure.** Apply `configs/initial/BR1.cfg`. Collect: `show crypto ikev2 sa`,
`show crypto session detail`, `debug crypto ikev2 error` (then `undebug all`), `show ip route`, `show ip cef
198.51.100.100`, `show ip access-lists WAN-IN`, and on the hub `journalctl -u strongswan -f` and `swanctl --list-sas`.

**Task 4 — Fault hunt.** Five faults are planted on BR1. Fix them **one at a time**, re-checking after each; the table in
section 11 tells you what to look for, section 12 has the answers.

**Task 5 — Policy on tunnel traffic.** From BR-PC: web to 192.0.2.80 works; `nc -vz 192.0.2.80 22` is dropped
(`cdfw-deny` in the hub's kernel log); `dig @10.255.53.53 phish.example.org` → NXDOMAIN with `BR1-TUNNEL-POLICY` in the
unbound log; `curl http://10.0.100.80:8080/` works and `nc -vz 10.0.100.80 22` is dropped. Note what the hub logs as
the client: the branch IP, but **no user** — per-user policy for branch users needs user identity (Secure Client on the
laptop, or SAML authentication on the web proxy).

**Task 6 — Failover.** Start `ping 192.0.2.80 repeat 10000` from BR-PC, take hub1 down (success criteria), watch DPD
remove Tunnel1 (`show interfaces Tunnel1` line protocol down), the floating route install via Tunnel2, and the hub
route `10.1.10.0/24 dev xfrm2` take over. Count lost pings. Restore hub1 and check pre-emption back to Tunnel1.

**Task 7 — SSE vs SASE reflection.** In the design document write which functions came from SSE (DNS policy, CDFW,
private access) and which from the network side of SASE (branch edge, path selection, tunnel redundancy), and what an
SD-WAN controller would add (central templates for the tunnels, application-aware path selection, automatic tunnel
creation to the SSE).

## 9. Verification

| Command (where) | What it proves |
|---|---|
| `show crypto ikev2 sa detailed` (BR1) | Two READY SAs, AES-GCM-256, DH group 19/20, local ID type e-mail |
| `show crypto ipsec sa \| include pkts\|local ident\|remote ident` (BR1) | encaps and decaps rising on both tunnels |
| `show interfaces Tunnel1 \| include protocol\|MTU` (BR1) | up/up, IP MTU 1400 |
| `show ip route 0.0.0.0` and `show ip route 198.51.100.100` (BR1) | overlay via Tunnel1, underlay via 203.0.113.5 |
| `ping 192.0.2.80 size 1400 df-bit source Gi2` (BR1) | path MTU behaviour through the tunnel |
| `swanctl --list-sas` (hub) | both IKE SAs and CHILD SAs with if_id 1/2 |
| `curl -o /dev/null -w '%{size_download}\n' http://192.0.2.80/5mb.bin` (BR-PC) | 5000000 — MSS clamp works |
| `journalctl -k \| grep cdfw-deny` (hub) | cloud-firewall denies are logged |

## 10. Expected Output

Representative:

```text
BR1# show crypto ikev2 sa
 IPv4 Crypto IKEv2  SA
Tunnel-id Local                 Remote                fvrf/ivrf            Status
1         203.0.113.6/500       198.51.100.100/500    none/none            READY
      Encr: AES-GCM, keysize: 256, PRF: SHA256, Hash: None, DH Grp:19, Auth sign: PSK, Auth verify: PSK
      Life/Active Time: 86400/412 sec
2         203.0.113.6/500       198.51.100.101/500    none/none            READY
      Encr: AES-GCM, keysize: 256, PRF: SHA256, Hash: None, DH Grp:19, Auth sign: PSK, Auth verify: PSK

BR1# show crypto ipsec sa interface Tunnel1 | include pkts
    #pkts encaps: 1842, #pkts encrypt: 1842, #pkts digest: 1842
    #pkts decaps: 1797, #pkts decrypt: 1797, #pkts verify: 1797

BR1# show ip route 0.0.0.0
Routing entry for 0.0.0.0/0, supernet
  Known via "static", distance 1, metric 0 (connected), candidate default path
  Routing Descriptor Blocks:
  * directly connected, via Tunnel1

SSE-HUB$ swanctl --list-sas | head -4
br1-hub1: #3, ESTABLISHED, IKEv2, ...
  local  'hub1.sse.example.com' @ 198.51.100.100[500]
  remote 'br1-tunnel@sse.example.com' @ 203.0.113.6[500]
  AES_GCM_16-256/PRF_HMAC_SHA2_256/ECP_256
```

## 11. Troubleshooting Scenarios

| # | Symptom on the pre-staged BR1 | Where to look |
|---|---|---|
| 1 | Tunnel destinations unreachable; Tunnel interfaces flap with "recursive routing" messages | `show ip route 198.51.100.100`, log `%TUN-5-RECURDOWN` |
| 2 | After fixing 1: `NO_PROPOSAL_CHOSEN` | `debug crypto ikev2 error`, hub log "no matching proposal" |
| 3 | After fixing 2: IKE_AUTH fails, hub logs "no peer config found" for `203.0.113.6` | IKE ID type/value: `show crypto ikev2 sa detailed`, hub `remote id` |
| 4 | After fixing 3: SAs up, `#pkts encaps` rising, `#pkts decaps: 0`, no traffic | `show ip access-lists WAN-IN` deny counter, `show crypto ipsec sa` |
| 5 | After fixing 4: small pages load, `5mb.bin` download stalls | `show interfaces Tunnel1` (MTU 1438 default), `ping size 1450 df-bit`, WEB-EXT drops ICMP unreachables |

## 12. Final Solution

| # | Root cause | Fix |
|---|---|---|
| 1 | No underlay routes: the only route to the hubs is the default route **through the tunnels themselves** | `ip route 198.51.100.100/101 255.255.255.255 203.0.113.5`; overlay default via Tunnel1, floating via Tunnel2 |
| 2 | IKEv2 proposal offers only DH group 14 (MODP-2048); head-end accepts ECP groups 19/20 | `group 19 20` |
| 3 | `identity local address`: BR1 sends an IPv4-address ID; head-end expects the tunnel ID as an **e-mail** ID | `identity local email br1-tunnel@sse.example.com` |
| 4 | WAN ACL allows UDP 500/4500 but not ESP (IP protocol 50); without NAT on the path, IPsec uses ESP directly | `permit esp host <hub> host 203.0.113.6` |
| 5 | Tunnel IP MTU too large for the path, PMTUD broken by servers that drop ICMP unreachables | `ip mtu 1400` + `ip tcp adjust-mss 1360` on both tunnels |

Final: [BR1.cfg](configs/final/BR1.cfg).

## 13. Lessons Learned

- Tunnel to SSE = an IKE contract: proposal, **ID type and value**, PSK, and traffic selectors must match the head-end.
- Separate underlay (host routes to the head-ends) and overlay (default via tunnels); recursive routing is the classic
  first failure.
- A WAN ACL must allow IKE (500), NAT-T (4500) **and** ESP when no NAT is present.
- Always set tunnel IP MTU and MSS clamp; do not rely on PMTUD across the Internet.
- Tunnel traffic has a network identity only; user-level policy requires user identity from an agent or proxy auth.
- Test failover with a measurement, not by reading the config.

## 14. Cleanup and Reset

1. `swanctl --terminate --ike br1-hub1; swanctl --terminate --ike br1-hub2` on SSE-HUB; `nft flush ruleset`; delete the
   xfrm and dummy interfaces (`ip link del xfrm1`, `xfrm2`, `dummy53`).
2. On WEB-EXT `nft delete table inet hostfw` and remove `/var/www/html/5mb.bin`.
3. Restore `configs/initial/BR1.cfg` to repeat, or delete and re-import the GNS3/CML project.
4. In a real tenant delete the network tunnel group and rotate its passphrase if it was ever shared.
