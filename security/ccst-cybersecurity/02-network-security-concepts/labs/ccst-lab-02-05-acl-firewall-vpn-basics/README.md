# Lab 02-05 — ACL, Firewall and VPN Basics

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-02-05-acl-firewall-vpn-basics` |
| Track / Module | Security — CCST Cybersecurity — [02 Basic Network Security Concepts](../../README.md) |
| Level | 1 Fundamentals — first ACLs, a host firewall and a first site-to-site VPN |
| Difficulty | Beginner |
| Estimated time | 180 minutes |
| Platforms | GNS3, EVE-NG, CML (5 nodes — fits CML-Free with IOL-XE) |
| Requirements | Cisco IOSv 15.9 with the security feature set (licensed CML image) or IOL-XE in CML-Free; Ubuntu Server 24.04 (SRV1) and Ubuntu/Alpine (PC1) — free |
| Exam mapping | CCST Cybersecurity 100-160 — 2.5 |
| Validation status | Static review — configs pass the repository linter; IKEv2/IPsec syntax from Cisco IOS 15 configuration guides; output representative |

## 1. Objective

- Write, apply and verify a **standard ACL** (management access) and an **extended ACL** (user traffic), and explain
  their placement, rule order and implicit deny.
- Protect a server with a **host-based stateful firewall** (ufw) in addition to the network ACLs (defense-in-depth).
- Build a **site-to-site IPsec VPN** with **IKEv2** and a routed tunnel interface (VTI), and prove that branch–HQ
  traffic is encrypted on the Internet path.
- Allow **only** the VPN into each site's WAN interface with an edge ACL.
- Describe where **NAC** would fit into this design (preview of Lab 02-09).

## 2. Scenario

A company has a head office (HQ) with one server and a new branch office with a few users. Today the branch reaches
the server through the Internet in cleartext, and anyone can try to log in to the routers. You connect the sites with
an encrypted tunnel, decide with ACLs who may use which service, keep SSH on routers and the server limited to
administrators, and add a host firewall on the server as a second layer.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| HQ-R1 | HQ edge router, VPN peer | IOSv 15.9 (CML/GNS3/EVE-NG); IOL-XE in CML-Free | 1 |
| BR-R1 | Branch edge router, VPN peer | IOSv 15.9 / IOL-XE | 1 |
| ISP | Simulated Internet | IOSv 15.9 / IOL-XE | 1 |
| SRV1 | HQ web/SSH server | Ubuntu Server 24.04 (`nginx`, `ufw`) | 1 |
| PC1 | Branch user (use address .21; change to .50 to act as the admin PC) | Ubuntu 24.04 or Alpine Linux (`curl`, `openssh-client`) | 1 |

IOSv is licensed (CML Personal/Enterprise); IOL-XE in CML-Free supports the same IKEv2/IPsec commands. Packet Tracer
supports ACLs and classic crypto-map IPsec but not every IKEv2 command shown here.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1 branch user<br/>10.1.10.21/24 (admin: .50)"] -- "Gi0/0 10.1.10.1<br/>ACL BRANCH-USERS-IN" --- BR["BR-R1"]
    BR -- "Gi0/1 198.51.100.2/30<br/>ACL WAN-IN" --- ISP["ISP<br/>Gi0/1 198.51.100.1<br/>Gi0/0 203.0.113.1"]
    ISP -- "Gi0/1 203.0.113.2/30<br/>ACL WAN-IN" --- HQ["HQ-R1"]
    HQ -- "Gi0/0 10.0.120.1" --- SRV1["SRV1 web + SSH<br/>10.0.120.10/24<br/>ufw"]
    BR == "Tunnel0 10.255.0.2 ⇄ 10.255.0.1<br/>IKEv2 + ESP (AES-256, SHA-256)" ==> HQ
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| HQ-R1 | Gi0/0 | 10.0.120.1/24 | HQ servers |
| HQ-R1 | Gi0/1 | 203.0.113.2/30 | WAN |
| HQ-R1 | Tunnel0 | 10.255.0.1/30 | VPN |
| BR-R1 | Gi0/0 | 10.1.10.1/24 | Branch users |
| BR-R1 | Gi0/1 | 198.51.100.2/30 | WAN |
| BR-R1 | Tunnel0 | 10.255.0.2/30 | VPN |
| ISP | Gi0/0 / Gi0/1 | 203.0.113.1/30 / 198.51.100.1/30 | Internet |
| SRV1 | eth0 | 10.0.120.10/24 | GW 10.0.120.1 |
| PC1 | eth0 | 10.1.10.21/24 (admin test: 10.1.10.50) | GW 10.1.10.1 |

## 6. VLAN Table

Not applicable — routed interfaces only; VLAN segmentation is Lab 02-07.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/HQ-R1.cfg](configs/final/HQ-R1.cfg) | IKEv2/IPsec VTI, WAN-IN edge ACL, standard ACL on VTY |
| [configs/final/BR-R1.cfg](configs/final/BR-R1.cfg) | IKEv2/IPsec VTI, WAN-IN edge ACL, extended ACL for branch users |
| [configs/final/ISP.cfg](configs/final/ISP.cfg) | Simulated Internet (no routes to private networks) |
| [scripts/srv1-ufw.sh](scripts/srv1-ufw.sh) | Host firewall on SRV1 |

## 8. Implementation Steps

### Task 1 — Baseline without security

Configure only interfaces and the default routes on the three routers (no crypto, no ACLs). From PC1, `ping
10.0.120.10` fails: the ISP does not route private addresses. This is why sites need a VPN (or public addressing,
which would expose everything).

### Task 2 — Site-to-site VPN with IKEv2

Paste the crypto sections and `Tunnel0` on both routers (same pre-shared key on both — type a lab value instead of
the placeholder), then the routes via `Tunnel0`. Read the configuration as two layers:

| Layer | Commands | Purpose |
|---|---|---|
| IKEv2 (control) | `proposal`, `policy`, `keyring`, `profile` | Authenticate the peer (PSK), agree on AES-256/SHA-256/ECDH group 19, create keys |
| IPsec / ESP (data) | `transform-set`, `ipsec profile`, `tunnel protection` | Encrypt and authenticate every packet that is routed into Tunnel0 |

From PC1: `ping 10.0.120.10` now works. On BR-R1: `show crypto ikev2 sa` (`READY`) and `show crypto ipsec sa`
(`#pkts encaps` / `#pkts decaps` increase).

### Task 3 — Prove encryption on the Internet path

Capture on the ISP–HQ link (GNS3/CML: right-click the link → *Capture*) while PC1 runs
`curl http://10.0.120.10/`. You see only **ESP** packets between 198.51.100.2 and 203.0.113.2 — no HTTP, no private
addresses. Compare with a capture on the PC1 link, where the HTTP request is readable.

### Task 4 — Extended ACL for branch users (close to the source)

Apply `BRANCH-USERS-IN` on BR-R1 Gi0/0 inbound. Test from PC1 (10.1.10.21):

| Test | Expected |
|---|---|
| `curl -I http://10.0.120.10/` | 200 OK (rule 10) |
| `ssh user@10.0.120.10` | Timeout (deny with log, rule 40) |
| `ping 10.0.120.10` | Replies (rule 50) |
| `ping 198.51.100.1` | Replies (last rule: other destinations allowed) |

Change PC1 to 10.1.10.50 and repeat SSH: allowed by rule 30. `show access-lists BRANCH-USERS-IN` shows which line
matched each test.

### Task 5 — Standard ACL for router management (close to the destination)

Apply `MGMT-SOURCES` with `access-class` on HQ-R1's VTY lines (and create the local user and SSH keys:
`crypto key generate rsa modulus 2048`, `ip ssh version 2`). SSH to 10.255.0.1 from PC1 at .21 fails, at .50
succeeds. A standard ACL only sees the source address — that is enough here because the destination (the router
itself) is fixed by where it is applied.

### Task 6 — Edge ACL: only the VPN may enter

Apply `WAN-IN` on both Gi0/1 interfaces. The tunnel stays up (IKE UDP 500/4500 and ESP permitted). From ISP, try
`telnet 203.0.113.2 22` — dropped and logged. Note that traffic **inside** the tunnel arrives on `Tunnel0`, not on
Gi0/1, so `WAN-IN` sees only the encrypted ESP packets.

### Task 7 — Host firewall on SRV1

```bash
sudo apt install -y nginx ufw
sudo bash srv1-ufw.sh
sudo ufw status verbose
```

Temporarily remove rule 40 from `BRANCH-USERS-IN` (simulate a router mistake) and try SSH from PC1 at .21 again: ufw
still blocks it (`sudo grep UFW /var/log/kern.log`). Restore the ACL line. This is defense-in-depth.

### Task 8 — Where does NAC fit?

Write three sentences: today any device plugged into the branch LAN gets an address and the same ACL rights as PC1.
With **NAC** (802.1X/MAB, Lab 02-09) the switch port would ask for credentials first and place the device in a VLAN
(users, guests, quarantine) whose ACL matches its identity.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| IKE | `show crypto ikev2 sa` | Status `READY`, encr AES-CBC 256, hash SHA256, DH group 19 |
| IPsec | `show crypto ipsec sa \| include pkts` | encaps and decaps increase on both peers |
| Tunnel | `show interfaces Tunnel0` | `line protocol is up` |
| Routing | `show ip route 10.0.0.0` (BR-R1) | Via Tunnel0 |
| ACL hits | `show access-lists` | Counters match the tests in tasks 4–6 |
| Host firewall | `sudo ufw status numbered` | Default deny incoming, 3 allow rules |
| Encryption on wire | ISP–HQ capture | Only ESP between the public addresses |

### Success criteria (measurable)

- [ ] All four task-4 tests give the expected result; ACL counters prove which line matched.
- [ ] SSH to HQ-R1 succeeds from exactly one branch address (10.1.10.50).
- [ ] The ISP–HQ capture contains 0 cleartext HTTP packets during the curl test.
- [ ] From ISP, 0 connections succeed to either router except IKE/ESP; `WAN-IN` deny counter > 0.
- [ ] With the router ACL line removed, SSH from .21 is still blocked by ufw.

## 10. Expected Output

Representative output:

```text
BR-R1# show crypto ikev2 sa
 IPv4 Crypto IKEv2  SA
Tunnel-id Local                 Remote                fvrf/ivrf            Status
1         198.51.100.2/500      203.0.113.2/500       none/none            READY
      Encr: AES-CBC, keysize: 256, PRF: SHA256, Hash: SHA256, DH Grp:19, Auth sign: PSK, Auth verify: PSK
      Life/Active Time: 86400/312 sec

BR-R1# show crypto ipsec sa | include pkts
    #pkts encaps: 42, #pkts encrypt: 42, #pkts digest: 42
    #pkts decaps: 40, #pkts decrypt: 40, #pkts verify: 40

BR-R1# show access-lists BRANCH-USERS-IN
Extended IP access list BRANCH-USERS-IN
    10 permit tcp 10.1.10.0 0.0.0.255 host 10.0.120.10 eq www (6 matches)
    20 permit tcp 10.1.10.0 0.0.0.255 host 10.0.120.10 eq 443
    30 permit tcp host 10.1.10.50 host 10.0.120.10 eq 22 (21 matches)
    40 deny tcp 10.1.10.0 0.0.0.255 10.0.120.0 0.0.0.255 eq 22 log (3 matches)
    50 permit icmp 10.1.10.0 0.0.0.255 10.0.120.0 0.0.0.255 echo (5 matches)
    60 deny ip 10.1.10.0 0.0.0.255 10.0.120.0 0.0.0.255 log
    70 permit ip 10.1.10.0 0.0.0.255 any (4 matches)
```

```text
SRV1$ sudo ufw status numbered
Status: active
     To                         Action      From
     --                         ------      ----
[ 1] 80,443/tcp                 ALLOW IN    10.0.0.0/8                 # web for all internal sites
[ 2] 22/tcp                     ALLOW IN    10.0.120.0/24              # ssh from HQ server LAN
[ 3] 22/tcp                     ALLOW IN    10.1.10.50                 # ssh from branch admin PC
```

## 11. Troubleshooting Scenarios

**Fault 1 — tunnel down, `show crypto ikev2 sa` is empty.** Break it: different pre-shared keys. Diagnose:
`debug crypto ikev2` shows authentication failure. Fix: identical key. (Also check that `WAN-IN` permits UDP 500/4500
and ESP — an over-strict edge ACL produces the same symptom.)

**Fault 2 — tunnel up but no traffic.** Break it: remove `ip route 10.0.0.0 255.255.0.0 Tunnel0` on BR-R1. Diagnose:
`show ip route 10.0.120.10` uses the default route to the ISP; `#pkts encaps` stays 0. Fix: route the remote LAN into
the tunnel — with a VTI, routing decides what is encrypted.

**Fault 3 — every user loses access after applying the extended ACL.** Break it: delete line 70. Root cause: implicit
deny. Fix: restore the final permit (or add explicit permits).

**Fault 4 — SSH from the admin PC is denied.** Break it: move line 30 below line 40 (resequence). Root cause: first
match wins — the broader deny matches first. Fix: specific rules before general ones.

## 12. Final Solution

BR-R1 and HQ-R1 run an IKEv2 (AES-256, SHA-256, group 19, PSK) IPsec VTI; the remote LANs are routed into
`Tunnel0`. Edge ACLs admit only IKE, NAT-T, ESP and diagnostic ICMP replies. Branch users may reach SRV1 on web and
ping, only the admin PC on SSH; router VTY access is limited by a standard ACL; SRV1 adds a ufw default-deny policy.

## 13. Lessons Learned

- ACLs: top-down, first match wins, implicit deny; standard near the destination, extended near the source.
- A VPN gives confidentiality and integrity across an untrusted network, but does not decide *who may use what* —
  ACLs and firewalls still do.
- With route-based VPNs (VTI), the routing table decides which traffic is encrypted.
- Network and host firewalls protect against each other's mistakes.

## 14. Cleanup and Reset

1. Routers: `write erase` and `reload`, or delete the project/nodes in the emulator.
2. SRV1: `sudo ufw --force reset && sudo ufw disable` if the VM is reused.
3. PC1: set the address back to 10.1.10.21.
