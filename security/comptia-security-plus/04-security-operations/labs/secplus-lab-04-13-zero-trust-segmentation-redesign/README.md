# Lab 04-13 — Zero-Trust Segmentation Redesign with a Testable Flow Matrix (8 Faults)

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-04-13-zero-trust-segmentation-redesign` |
| Track / Module | Security — CompTIA Security+ — [04 Security Operations](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 360 minutes |
| Platforms | GNS3, VirtualBox, Hyper-V (the namespace bench runs on one Linux VM) |
| Requirements | Ubuntu Server 24.04 VM with root, nftables, iproute2, Python 3.10+; optional Open vSwitch, Suricata, LibreNMS, Keycloak/FreeRADIUS from earlier labs |
| Exam mapping | CompTIA Security+ SY0-801 — 4.1.a, 4.1.b, 4.1.g, 4.1.i, 4.1.j, 4.1.m, 4.4.f, 4.4.h, 4.5.f, 4.5.h |
| Validation status | The namespace bench was **executed** while writing the lab (Linux, nftables, Python 3.13): the faulty, partially fixed and final rulesets were loaded and the flow matrix was tested; that output is real. The kernel used had no IPv6, so flows 15–16 were skipped and the IPv6 fault was checked only by review. The GNS3 topology, Suricata, LibreNMS and identity layers are static review |

> **Safety note.** `zt_netns.py` creates and deletes network namespaces named `zt-*` and changes forwarding inside
> them only. Run it on a disposable lab VM as root, never on a production host.

## 1. Objective

- Turn a business-level **flow matrix** into a default-deny ruleset (zero trust: no implicit trust by network location) (4.1.j, 4.1.b).
- Make the policy **testable**: every allowed and every denied flow is an automated check (4.1.a — the ruleset is a baseline).
- Restrict **privileged access** to a jump host / PAW and isolate OT (4.5.f, 4.5.h).
- Place the **IDS** on a mirror port for east-west visibility and connect the **NMS** (4.1.i, 4.4.f, 4.4.h).
- Add **identity and device signals** from NAC and MDM to the access decision (4.1.m, 4.1.g).
- Find **eight injected faults**, including faults that hide other faults, and an unfiltered IPv6 path.

## 2. Scenario

After the ransomware incident (lab 04-12) the board approved a "zero-trust" programme. The firewall you inherit was
built by a team that left: it nominally denies by default, but "temporary" rules, a broad DMZ rule and a copy-paste
mistake make it close to flat. The CISO wants proof — not a diagram — that each zone can reach only what it needs.

## 3. Required Devices

| Device | Role | Bench (namespaces) | Full topology image | vCPU / RAM |
|---|---|---|---|---|
| FW01 | Policy enforcement point | `zt-fw01` with one bridge per zone | Ubuntu Server 24.04 (nftables) | 1 / 1 GB |
| CL01, FIN01 | USERS, FINANCE clients | `zt-cl01`, `zt-fin01` | Ubuntu Server 24.04 | 1 / 512 MB each |
| DC01, APP01 | SERVERS: directory and business app ports | `zt-dc01`, `zt-app01` | Ubuntu Server 24.04 (listeners) | 1 / 512 MB each |
| WEB01 | DMZ web | `zt-web01` | Ubuntu Server 24.04 | 1 / 512 MB |
| JUMP01 | MGMT jump host / PAW | `zt-jump01` | Ubuntu Server 24.04 | 1 / 512 MB |
| SIEM01 | SECOPS syslog | `zt-siem01` | Ubuntu Server 24.04 | 1 / 512 MB |
| PLC01 | OT (Modbus/TCP port) | `zt-plc01` | Ubuntu Server 24.04 | 1 / 512 MB |
| INET01 | Internet hosts 203.0.113.200, 198.51.100.10 | `zt-inet` | Ubuntu Server 24.04 | 1 / 512 MB |
| OVS1, IDS01 | Switch with mirror, Suricata | — (full topology only) | Open vSwitch, Suricata 7 | 2 / 4 GB for IDS01 |

## 4. Topology

```mermaid
flowchart TB
    FW01["FW01 · policy drop<br/>inet table (IPv4 + IPv6)"]
    FW01 --- U["USERS 10.0.10.0/24<br/>CL01 .50 · 2001:db8:10::50"]
    FW01 --- F["FINANCE 10.0.20.0/24<br/>FIN01 .50"]
    FW01 --- S["SERVERS 10.0.110.0/24<br/>DC01 .10 · APP01 .40 / 2001:db8:110::40"]
    FW01 --- D["DMZ 10.0.150.0/24<br/>WEB01 .20"]
    FW01 --- M["MGMT 10.0.99.0/24<br/>JUMP01 .5"]
    FW01 --- C["SECOPS 10.0.160.0/24<br/>SIEM01 .10"]
    FW01 --- O["OT 10.0.200.0/24<br/>PLC01 .20"]
    FW01 --- I["INTERNET<br/>203.0.113.200 · 198.51.100.10"]
    S -. "OVS mirror VLAN 110/150" .-> IDS["IDS01 Suricata"]
```

## 5. IP Addressing Table

| Host | Zone | IPv4 | IPv6 | Listening TCP ports (bench) |
|---|---|---|---|---|
| FW01 | all | .1 in every zone; 203.0.113.1, 198.51.100.1 | 2001:db8:10::1, 2001:db8:110::1 | — |
| CL01 | USERS | 10.0.10.50/24 | 2001:db8:10::50/64 | 445 |
| FIN01 | FINANCE | 10.0.20.50/24 | — | 445 |
| DC01 | SERVERS | 10.0.110.10/24 | — | 22, 88, 389, 445 |
| APP01 | SERVERS | 10.0.110.40/24 | 2001:db8:110::40/64 | 22, 443, 8081, 8443 |
| WEB01 | DMZ | 10.0.150.20/24 | — | 22, 443 |
| JUMP01 | MGMT | 10.0.99.5/24 | — | — |
| SIEM01 | SECOPS | 10.0.160.10/24 | — | 514 |
| PLC01 | OT | 10.0.200.20/24 | — | 502 |
| INET01 | INTERNET | 203.0.113.200/24, 198.51.100.10/24 | — | 443 |

Source of truth: [data/hosts.csv](data/hosts.csv) and [data/zones.csv](data/zones.csv).

## 6. VLAN Table

| VLAN | Zone | Subnet | Trust decision |
|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | Users reach web, AD and the business app only; NAC posture required (lab 04-07) |
| 20 | FINANCE | 10.0.20.0/24 | As USERS plus the finance app 8443 |
| 99 | MGMT | 10.0.99.0/24 | Jump host: SSH to servers/DMZ, Modbus to OT; reached only via MFA (lab 04-04) |
| 110 | SERVERS | 10.0.110.0/24 | No direct Internet egress; logs to SIEM |
| 150 | DMZ | 10.0.150.0/24 | Web → app back end 8081 and the update mirror only; never to AD |
| 160 | SECOPS | 10.0.160.0/24 | Receives logs from every zone |
| 200 | OT | 10.0.200.0/24 | Initiates nothing to IT; reached only from the jump host |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/flow-matrix.csv](data/flow-matrix.csv) | 17 required allow/deny flows with business reasons — the policy as data |
| [configs/faulty/FW01-zt.nft](configs/faulty/FW01-zt.nft) | Inherited ruleset with eight faults |
| [configs/final/FW01-zt.nft](configs/final/FW01-zt.nft) | Final default-deny ruleset (one `inet` table, sets, comments, logged drops) |
| [scripts/zt_netns.py](scripts/zt_netns.py) | Namespace bench: `up`, `load`, `test`, `down` |

## 8. Implementation Steps

**Task 1 — Policy before rules (4.1.b, 4.5.h)**

1. Read `data/flow-matrix.csv`. For every row, name the business owner and the reason; add any flow you think is
   missing (DNS, NTP, update servers) and mark it as a change request rather than silently allowing it.
2. Write down the zero-trust elements in your design: **policy engine/administrator** (the flow matrix plus the
   identity provider and NAC), **policy enforcement points** (FW01, the WAF from lab 04-08, host firewalls), implicit
   trust zones kept as small as possible, and continuous verification (logging, IDS).

**Task 2 — Build the bench and test the inherited ruleset**

1. `sudo python3 scripts/zt_netns.py up`
2. `sudo python3 scripts/zt_netns.py load configs/faulty/FW01-zt.nft && sudo python3 scripts/zt_netns.py test`
3. Record every failing flow. Do **not** edit the matrix to make tests pass.

**Task 3 — Fix iteratively and find the masked faults**

1. Copy the faulty file to `work.nft`, fix one fault at a time, `load` and `test` after each change.
2. Watch for flows that **start failing after a fix** — a broad rule was hiding a second mistake.
3. Read the ruleset for faults the bench cannot show on your kernel (IPv6) and for observability (are drops logged?).
4. Finish when `test` reports all flows as intended and your file is equivalent to the final one.

**Task 4 — Monitoring of the new design (4.1.i, 4.4.f, 4.4.h)**

1. In the full topology mirror VLAN 110 and 150 on OVS1 to IDS01 (as in lab 04-02) — east-west traffic between servers
   never crosses FW01, so the sensor sees what the firewall cannot.
2. Ship FW01 `FW01-DENY` log lines to SIEM01 (lab 04-09) and add a dashboard panel "denied flows by source zone".
   A spike from OT or SERVERS towards the Internet is an incident lead.
3. Add FW01 and OVS1 to LibreNMS (SNMPv3) for interface and CPU monitoring.

**Task 5 — Identity and device signals (4.1.m, 4.1.g)**

1. Network location alone must not grant trust. Describe how the USERS/FINANCE VLAN assignment already depends on
   802.1X identity and posture (lab 04-07), and how MDM compliance feeds that posture.
2. For the finance app, add an identity-aware layer: the WAF/reverse proxy from lab 04-08 authenticates users against
   Keycloak (OIDC) and checks the `finance` group before forwarding to 8443 — so a finance laptop with a stolen session
   from a non-compliant device is still refused.

**Task 6 — Clean up the bench**

`sudo python3 scripts/zt_netns.py down`

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Inherited ruleset: 5 flows fail on the first run; 2 more appear after the first five fixes | `test` output, your fix log |
| 2 | Final ruleset: every IPv4 flow as intended (15/15) and, on an IPv6-capable VM, 17/17 | `test` output |
| 3 | All eight faults named with the rule that caused each | Your answer compared with the key |
| 4 | Ruleset uses one `inet` table, `policy drop`, sets, comments and a logged final drop | `nft list ruleset` in `zt-fw01` |
| 5 | Mirror and deny-log panel implemented (full topology) or documented (bench) | Suricata/SIEM screenshot or design note |
| 6 | Identity-aware access to the finance app described or implemented | Design note / WAF config |

## 10. Expected Output

Real output while writing the lab (kernel without IPv6):

```text
$ sudo python3 scripts/zt_netns.py up
note: kernel without IPv6 - IPv6 addresses and IPv6 flows are skipped
bench up: 9 hosts in 8 zones behind zt-fw01

$ sudo python3 scripts/zt_netns.py load configs/faulty/FW01-zt.nft && sudo python3 scripts/zt_netns.py test
PASS  1 cl01   ->       10.0.150.20:443   expect allow got allow  users -> public web via DMZ
PASS  2 cl01   ->       10.0.110.10:445   expect allow got allow  users -> AD (SMB/GPO)
PASS  3 cl01   ->       10.0.110.40:443   expect allow got allow  users -> business app
FAIL  4 cl01   ->       10.0.110.40:8443  expect deny  got allow  finance app is for FINANCE only
PASS  5 fin01  ->       10.0.110.40:8443  expect allow got allow  finance -> finance app
FAIL  6 cl01   ->       10.0.110.40:22    expect deny  got allow  admin protocols only from the jump host
PASS  7 jump01 ->       10.0.110.40:22    expect allow got allow  jump host -> server SSH
PASS  8 web01  ->       10.0.110.40:8081  expect allow got allow  DMZ web -> app back end only
FAIL  9 web01  ->       10.0.110.10:445   expect deny  got allow  DMZ must never reach AD
FAIL 10 cl01   ->       10.0.200.20:502   expect deny  got allow  OT not reachable from IT users
PASS 11 jump01 ->       10.0.200.20:502   expect allow got allow  OT maintenance only via jump host
FAIL 12 app01  ->     203.0.113.200:443   expect deny  got allow  servers have no direct Internet egress
PASS 13 web01  ->     198.51.100.10:443   expect allow got allow  DMZ web -> approved update mirror
PASS 14 app01  ->       10.0.160.10:514   expect allow got allow  every zone may send logs to the SIEM
SKIP 15 cl01   ->  2001:db8:110::40:22    (no IPv6 in this kernel)
SKIP 16 cl01   ->  2001:db8:110::40:443   (no IPv6 in this kernel)
PASS 17 plc01  ->       10.0.110.10:445   expect deny  got deny   OT cannot initiate to IT
10/15 flows as intended, 2 skipped

# after fixing the five visible faults:
FAIL  5 fin01  ->       10.0.110.40:8443  expect allow got deny   finance -> finance app
FAIL 11 jump01 ->       10.0.200.20:502   expect allow got deny   OT maintenance only via jump host
13/15 flows as intended, 2 skipped

$ sudo python3 scripts/zt_netns.py load configs/final/FW01-zt.nft && sudo python3 scripts/zt_netns.py test | tail -1
15/15 flows as intended, 2 skipped
```

On an IPv6-capable VM, the faulty ruleset additionally fails flow 15 (`got allow`), because an `ip` table never sees
IPv6 packets (expected result; not executed here).

## 11. Troubleshooting Scenarios

The eight faults in `configs/faulty/FW01-zt.nft`:

| # | Symptom in the flow test | Hint |
|---|---|---|
| F1 | Flow 6: users reach SSH on servers | Look at a set, not at a rule |
| F2 | Flow 9: DMZ reaches AD | A "quick fix" comment |
| F3 | Flow 10: users reach the PLC | Compare prefix lengths |
| F4 | Flow 4: users reach the finance app | A port list |
| F5 | Flow 12: servers reach the Internet | A rule marked TEMP |
| F6 | Flow 11 fails after F3 is fixed | Count the port digits |
| F7 | Flow 5 fails after F4 is fixed | Compare a set with the VLAN table |
| F8 | Flow 15 (IPv6) allowed — or not testable at all | Look at the table family |

<details><summary>Answer key</summary>

| # | Root cause | Fix | Lesson |
|---|---|---|---|
| F1 | `mgmt_src` contains `10.0.10.0/24` | Only `10.0.99.5` | Admin access from a PAW/jump host only; review set members, not just rules |
| F2 | `ip saddr 10.0.150.0/24 ip daddr 10.0.110.0/24 accept` | `ip saddr 10.0.150.20 ip daddr 10.0.110.40 tcp dport 8081 accept` | Quick fixes outlive their tickets; least privilege per flow |
| F3 | OT rule source `10.0.0.0/16` | Delete it; keep the `@mgmt_src` rule | Broad prefixes turn segmentation into decoration |
| F4 | `tcp dport { 443, 8443 }` for all users | `tcp dport 443` | Group-specific services need their own rule |
| F5 | `ip saddr 10.0.110.0/24 ip daddr != 10.0.0.0/8 accept` ("TEMP") | Delete; use a proxy/update mirror allow list | Temporary rules need an expiry; server egress is exfiltration's path (lab 04-12) |
| F6 | Jump → PLC on port `503` | `502` (Modbus/TCP) | Masked by F3: test after every change, not only at the end |
| F7 | `fin_nets` is `10.0.21.0/24` | `10.0.20.0/24` | Masked by F4; generate sets from IPAM |
| F8 | `table ip fw01` — IPv6 is not filtered at all | `table inet fw01` with explicit `ip6` rules | Dual-stack networks need one policy for both families |

Observability gap (not counted): the faulty final rule `counter drop` has no `log` — denied flows never reach the SIEM.
</details>

## 12. Final Solution

[configs/final/FW01-zt.nft](configs/final/FW01-zt.nft) implements the matrix with one `inet` table, `policy drop`,
named sets for management sources, user and finance networks, comments with the business reason, and a counted, logged
final drop. The bench proves 15/15 IPv4 flows (17/17 with IPv6). Server and DMZ segments are mirrored to IDS01, deny
logs feed a SIEM panel, FW01 and OVS1 are monitored by LibreNMS, and finance access additionally requires an identity-
and posture-checked session at the reverse proxy.

## 13. Lessons Learned

- A flow matrix that can be executed is the difference between a zero-trust slide and zero-trust segmentation.
- Broad rules hide other mistakes; fix and re-test one change at a time.
- Sets and prefixes deserve the same review as rules.
- IPv6 is a separate path unless the policy covers both families.
- Network segmentation is one signal; identity and device health decide the rest.

## 14. Cleanup and Reset

1. `sudo python3 scripts/zt_netns.py down` (removes all `zt-*` namespaces and listener processes).
2. Full topology: `sudo nft flush ruleset` on FW01 or revert it to a checkpoint; remove the OVS mirror
   (`ovs-vsctl clear Bridge ovs1 mirrors`).
3. Delete your `work.nft` copies if they are no longer needed.
