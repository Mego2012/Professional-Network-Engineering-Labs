# Lab 02-11 — Secure Access Troubleshooting: Six Layered Faults in ACLs, NAT, IPv6 and IPsec

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-02-11-secure-access-troubleshooting` |
| Track / Module | Security — CCST Cybersecurity — [02 Basic Network Security Concepts](../../README.md) |
| Level | 3 Advanced — fault isolation across addressing, NAT, ACLs, IPv6 and a site-to-site VPN |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | GNS3, EVE-NG, CML (5 nodes — fits CML-Free with IOL-XE) |
| Requirements | Cisco IOSv 15.9 (licensed CML image) or IOL-XE (CML-Free) with IKEv2/IPsec support; two Ubuntu/Alpine hosts (`nginx`, `openssh-server`, `netcat-openbsd`, `traceroute`, `curl`) — free |
| Exam mapping | CCST Cybersecurity 100-160 — 2.2, 2.5 |
| Validation status | Static review — configs pass the repository linter; `shellcheck` on the test script. Not run on devices; output representative |

## 1. Objective

- Restore secure connectivity between a branch and HQ by finding **six faults that hide behind each other**.
- Use a written **acceptance test matrix** (requirements R1–R7) and a test script to measure progress.
- Apply a repeatable method: follow the packet (routing → NAT → ACL → tunnel → return path), prove each hypothesis
  with a command, change one thing, retest.
- Practise the classic mistakes: ACL **order**, **wildcard** masks, **NAT** of VPN traffic, **stateless** return
  traffic, **IPv6** bypassing IPv4-only filters, and an **IPsec proposal** mismatch.

## 2. Scenario

A contractor "tidied up" the router configurations of *Corp Example* on Friday. On Monday the branch cannot reach
the HQ web application, the branch admins cannot manage HQ, and a vulnerability scan from the Internet flags SSH open
on an HQ server. You get the routers' running configurations ([configs/broken](configs/broken)), the requirements and
four hours. Some faults only become visible after others are fixed.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| HQ-R1 | HQ edge router: VPN, server ACLs, management access | IOSv 15.9 / IOL-XE | 1 |
| BR-R1 | Branch edge router: VPN, PAT, user ACL | IOSv 15.9 / IOL-XE | 1 |
| ISP | Provider; Internet host 198.51.100.100 and IPv6 2001:db8:ffff:100::100 | IOSv 15.9 / IOL-XE | 1 |
| SRV1 | HQ server: HTTPS application and SSH | Ubuntu Server 24.04 (`nginx`, `openssh-server`) | 1 |
| PC-BR | Branch admin PC 10.2.10.40 | Ubuntu 24.04 / Alpine (`netcat-openbsd`, `curl`, `traceroute`) | 1 |

## 4. Topology

```mermaid
flowchart LR
    PCBR["PC-BR admin<br/>10.2.10.40"] -- "Gi0/0 10.2.10.1/24<br/>BRANCH-USERS-IN, NAT inside" --- BR["BR-R1"]
    BR -- "Gi0/1 203.0.113.5/30<br/>NAT outside, WAN-IN" --- ISP["ISP<br/>Lo0 198.51.100.100<br/>2001:db8:ffff:100::100"]
    ISP -- "203.0.113.2/30 — 203.0.113.1/30<br/>2001:db8:ffff:1::/64" --- HQ["HQ-R1<br/>WAN-IN (+ WAN-IN-V6)"]
    HQ -- "Gi0/2 10.1.20.1/24<br/>2001:db8:1:20::1/64<br/>SERVERS-IN" --- SRV1["SRV1<br/>10.1.20.10<br/>2001:db8:1:20::10"]
    BR == "Tunnel0 IKEv2/IPsec VTI<br/>10.255.0.2 — 10.255.0.1" ==- HQ
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 |
|---|---|---|---|
| HQ-R1 | Gi0/1 | 203.0.113.1/30 | 2001:db8:ffff:1::1/64 |
| HQ-R1 | Gi0/2 | 10.1.20.1/24 | 2001:db8:1:20::1/64 |
| HQ-R1 | Tunnel0 | 10.255.0.1/30 | — |
| BR-R1 | Gi0/0 | 10.2.10.1/24 | — |
| BR-R1 | Gi0/1 | 203.0.113.5/30 | — |
| BR-R1 | Tunnel0 | 10.255.0.2/30 | — |
| ISP | Gi0/0 / Gi0/1 | 203.0.113.2/30 / 203.0.113.6/30 | 2001:db8:ffff:1::2/64 / — |
| ISP | Lo0 | 198.51.100.100/32 | 2001:db8:ffff:100::100/128 |
| SRV1 | eth0 | 10.1.20.10/24 gw .1 | 2001:db8:1:20::10/64 gw ::1 |
| PC-BR | eth0 | 10.2.10.40/24 gw .1 | — |

## 6. VLAN Table

No VLANs: each site LAN is a routed interface.

| Network | Purpose |
|---|---|
| 10.1.20.0/24, 2001:db8:1:20::/64 | HQ servers |
| 10.2.10.0/24 (admins 10.2.10.32–63 = 10.2.10.32/27) | Branch users and admins |
| 10.255.0.0/30 | VTI transit |
| 203.0.113.0/30, 203.0.113.4/30 | WAN links (documentation range) |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/broken/HQ-R1.cfg](configs/broken/HQ-R1.cfg), [configs/broken/BR-R1.cfg](configs/broken/BR-R1.cfg) | Start here — contain the faults |
| [configs/final/HQ-R1.cfg](configs/final/HQ-R1.cfg), [configs/final/BR-R1.cfg](configs/final/BR-R1.cfg) | Answer configurations |
| [configs/final/ISP.cfg](configs/final/ISP.cfg) | Provider (no faults) |
| [scripts/test-matrix.sh](scripts/test-matrix.sh) | Acceptance tests R1–R6 from PC-BR, plus a traceroute |

**Requirements (acceptance matrix)**

| ID | Requirement | Tested from |
|---|---|---|
| R1 | Branch can ping SRV1 | PC-BR (script) |
| R2 | Branch reaches SRV1 HTTPS 443 through the encrypted tunnel | PC-BR (script + traceroute) |
| R3 | Branch admins (10.2.10.32/27) can SSH to HQ-R1 | PC-BR (script) |
| R4 | Branch admins can SSH to SRV1 | PC-BR (script) |
| R5 | Nothing else from the branch reaches HQ servers (e.g. 3389) | PC-BR (script) |
| R6 | Branch users reach the Internet via PAT | PC-BR (script) |
| R7 | From the Internet, only HTTPS to SRV1 is reachable over IPv4 **and IPv6** | ISP: `telnet 2001:db8:1:20::10 22 /source-interface Loopback0` must fail, port 443 must connect |

## 8. Implementation Steps

### Task 1 — Load the broken lab and baseline

Load the **broken** configs on HQ-R1 and BR-R1 and the ISP config. On SRV1 run nginx with TLS on 443 (self-signed is
fine) and SSH; on PC-BR set 10.2.10.40/24. Run `./test-matrix.sh` and save the output — this is your baseline
(expected: most requirements fail).

### Task 2 — Method

For every failing requirement, write one line per step before you change anything:

1. **Routing** — `show ip route <dst>` on each hop: where does the packet go?
2. **NAT** — `show ip nat translations`, `show ip nat statistics`: is it translated, and should it be?
3. **ACLs** — `show access-lists`, `show ip interface <if> | include access list`: which line matches (counters)?
4. **Tunnel** — `show crypto ikev2 sa`, `show crypto ipsec sa | include pkts|peer`, `show interfaces Tunnel0`.
5. **Return path** — the reply is a new packet with its own route, NAT and ACL checks.

Use `debug crypto ikev2` only briefly and `undebug all` afterwards.

### Task 3 — Fix, one change at a time

After each change rerun the script and record which requirement changed. Six faults exist; the README does not say
on which router.

### Task 4 — IPv6

R7 is easy to forget because nothing in the branch uses IPv6. From ISP test SRV1's IPv6 address on ports 22 and 443,
compare with the IPv4 policy, and fix the gap.

### Task 5 — Write the change record

For each fault: symptom, evidence (command + output line), root cause, fix, requirement(s) restored.

## 9. Verification

| Check | Command | Expected (final) |
|---|---|---|
| Tunnel | `show crypto ikev2 sa` | Status READY on both routers |
| Encryption counters | `show crypto ipsec sa \| include encaps\|decaps` | Both increasing while the script runs |
| Route to HQ | `show ip route 10.1.20.10` (BR-R1) | via Tunnel0 |
| NAT | `show ip nat translations` | Only Internet-bound flows; none to 10.1.x.x |
| ACLs | `show access-lists` | Permit lines for R1–R4 match; deny lines match for R5 |
| IPv6 | `show ipv6 access-list WAN-IN-V6` | Deny counter rises on the port-22 test from ISP |
| Script | `./test-matrix.sh` | `TOTAL: 6 pass, 0 fail`, traceroute via 10.255.0.1 |

### Success criteria (measurable)

- [ ] `test-matrix.sh` shows 6/6 PASS and the traceroute goes through 10.255.0.1.
- [ ] R7: from ISP, IPv6 port 22 to SRV1 fails and port 443 connects.
- [ ] 6/6 faults documented with symptom, evidence, root cause and fix.
- [ ] No permit-any shortcuts added: R5 still blocked, `deny … log` lines still present.

## 10. Expected Output

Representative output of the script against the **broken** configs and after all fixes:

```text
FAIL  R1  branch -> SRV1 ping                                 (expected ok, got blocked)
FAIL  R2  branch -> SRV1 HTTPS (443)                          (expected ok, got blocked)
FAIL  R3  admin PC -> HQ-R1 SSH (22)                          (expected ok, got blocked)
FAIL  R4  admin PC -> SRV1 SSH (22)                           (expected ok, got blocked)
PASS  R5  branch -> SRV1 RDP (3389) must be blocked           (expected blocked)
PASS  R6  branch -> Internet host ping                        (expected ok)

path to SRV1 (should be 10.2.10.1 -> 10.255.0.1 -> 10.1.20.10, never 203.0.113.x):
 1  10.2.10.1  1.2 ms
 2  203.0.113.6  3.1 ms
 3  203.0.113.6  !H

TOTAL: 2 pass, 4 fail
```

```text
PASS  R1  branch -> SRV1 ping                                 (expected ok)
PASS  R2  branch -> SRV1 HTTPS (443)                          (expected ok)
PASS  R3  admin PC -> HQ-R1 SSH (22)                          (expected ok)
PASS  R4  admin PC -> SRV1 SSH (22)                           (expected ok)
PASS  R5  branch -> SRV1 RDP (3389) must be blocked           (expected blocked)
PASS  R6  branch -> Internet host ping                        (expected ok)
...
TOTAL: 6 pass, 0 fail
```

## 11. Troubleshooting Scenarios

The six faults in [configs/broken](configs/broken), in the order they typically surface:

| # | Layer | Symptom you see |
|---|---|---|
| F1 | Routing + NAT | Traceroute to SRV1 goes to the ISP; HQ traffic is translated to 203.0.113.5 |
| F2 | IPsec | After F1, Tunnel0 is up/down or no IKEv2 SA; no encaps/decaps |
| F3 | ACL order | After F2, ping and HTTPS from the branch are denied on BR-R1 |
| F4 | Stateless return traffic | After F3, SYN reaches SRV1 (tcpdump) but the connection never completes |
| F5 | Wildcard mask | Admin PC 10.2.10.40 still cannot SSH to HQ-R1; a PC at 10.2.10.32 could |
| F6 | IPv6 | From the Internet, SSH to SRV1 over IPv6 works although IPv4 is blocked |

<details><summary>Answer key</summary>

**F1 — Route to HQ via the WAN instead of the tunnel (BR-R1).** `show ip route 10.1.20.10` → via 203.0.113.6;
`show ip nat translations` shows 10.2.10.40 → 203.0.113.5 entries towards 10.1.20.10. The traffic leaves unencrypted,
gets PAT-ed, and the ISP has no route to 10.1.0.0/16 (traceroute `!H`). Fix: `ip route 10.1.0.0 255.255.0.0 Tunnel0`
and add `deny ip 10.2.0.0 0.0.255.255 10.1.0.0 0.0.255.255` at the top of `NAT-BRANCH` so VPN traffic is never
translated, even if a route is wrong again. Restores the path for R1–R4.

**F2 — IKEv2 proposal mismatch (BR-R1 uses DH group 14, HQ-R1 group 19).** `show crypto ikev2 sa` empty or not
READY; `debug crypto ikev2` shows the initiator's proposal rejected (no proposal chosen). `show crypto ikev2 proposal`
on both sides makes the difference obvious. Fix: `group 19` on BR-R1 (both sides must share at least one proposal).

**F3 — ACL order (BR-R1 `BRANCH-USERS-IN`).** The broad `deny ip 10.2.10.0 … 10.0.0.0 0.255.255.255 log` is line 1,
so the specific permits below it never match (`show access-lists` counters, `%SEC-6-IPACCESSLOGP … denied`). Fix:
specific permits first, then the broad deny, then the Internet permit.

**F4 — Return traffic written as if it were a request (HQ-R1 `SERVERS-IN`).** The broken line permits
*destination* port 443 from the servers, but replies have *source* port 443 and an ephemeral destination port; SSH
replies have no line at all. tcpdump on SRV1 shows SYN in, SYN-ACK out; HQ-R1 deny counter rises. Fix: `permit tcp
10.1.20.0 0.0.0.255 eq 443 10.2.10.0 0.0.0.255 established` and the equivalent for source port 22 to the admin
range. Note: `established` only checks the ACK/RST bits — a stateful firewall or reflexive ACL/zone-based firewall
would be stronger.

**F5 — Wildcard mask (HQ-R1 `MGMT-SOURCES`).** `permit 10.2.10.32 0.0.0.32` means "last octet must match .32 in every
bit except bit 32" → matches only 10.2.10.0 and 10.2.10.32. The admin range 10.2.10.32–63 is a /27 = wildcard
`0.0.0.31`. `show access-lists MGMT-SOURCES`: the deny counter rises when 10.2.10.40 connects. Fix: `0.0.0.31`
(check with `cidr_practice.py check 10.2.10.32/27` from Lab 02-02).

**F6 — No IPv6 filter on the WAN (HQ-R1).** `show ipv6 interface Gi0/1 | include list` shows no traffic filter; from
ISP `telnet 2001:db8:1:20::10 22 /source-interface Loopback0` connects. IPv4 ACLs do not apply to IPv6. Fix: the
`WAN-IN-V6` IPv6 ACL (allow ND, packet-too-big, echo-reply and HTTPS to SRV1) applied with `ipv6 traffic-filter
WAN-IN-V6 in`. Restores R7.

</details>

## 12. Final Solution

[configs/final](configs/final): BR-R1 routes HQ prefixes into Tunnel0, never NATs site-to-site traffic, agrees on the
IKEv2 proposal (AES-256, SHA-256, group 19), and orders its user ACL from specific to general. HQ-R1 permits server
replies by source port with `established`, allows SSH only from the branch admin /27 with the correct wildcard, and
filters IPv6 on the WAN with the same intent as IPv4.

## 13. Lessons Learned

- Faults hide behind each other: retest the whole matrix after every fix.
- Follow the packet and its reply: routing, NAT, ACL and tunnel checks apply in both directions.
- ACLs are first-match; wildcards are bitwise — test what must fail as well as what must work.
- Exempt VPN traffic from NAT explicitly; do not rely on routes alone.
- Every IPv4 control needs an IPv6 equivalent on dual-stack interfaces.

## 14. Cleanup and Reset

1. To repeat the lab, reload HQ-R1 and BR-R1 with the **broken** configs.
2. Otherwise `write erase` + `reload` on all routers, or delete the emulator project.
3. SRV1/PC-BR: revert VM snapshots or stop nginx/SSH and remove static addresses.
