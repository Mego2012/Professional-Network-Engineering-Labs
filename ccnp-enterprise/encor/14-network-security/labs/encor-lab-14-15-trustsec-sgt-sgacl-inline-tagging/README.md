# Lab 14-15 — Cisco TrustSec on IOS XE: Static SGT Classification, Inline Tagging and SGACL Enforcement

**Scope:** Exam — ENCOR 350-401 v1.2

| Item | Value |
|---|---|
| Lab ID | `encor-lab-14-15-trustsec-sgt-sgacl-inline-tagging` |
| Track / Module | CCNP ENCOR — [14 Network Security](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Catalyst 8000V 17.x for R1/R2 (CML reference image; TrustSec feature support depends on image and release — see section 3); Ubuntu EMP, CON, SRV (free). 5 nodes — fits CML-Free. No ISE needed |
| Exam mapping | ENCOR 350-401 v1.2 — 5.4.d TrustSec |
| Validation status | Static review — configs checked by `tools/lint_configs.py`; not run on an emulator. Confirm `cts manual` and `cts role-based enforcement` support on your Catalyst 8000V release before starting |

## 1. Objective

- Explain the three TrustSec functions — classification, propagation, enforcement — and why policy based on groups survives readdressing.
- Classify endpoints with static IP/subnet-to-SGT mappings and verify the binding table.
- Propagate SGTs inline (Cisco Meta Data, EtherType 0x8909) on a trusted link and see the tag in a capture.
- Define role-based ACLs and an SGT matrix and enforce them at the egress device.
- Troubleshoot one-sided tagging, stateless return traffic and unknown/default SGT behaviour.

## 2. Scenario

Contractors and employees share the same campus, and the web server team is tired of maintaining IP-based ACLs every
time a VLAN is renumbered. The policy is simple: **employees → web server: HTTP, HTTPS, ICMP; contractors → web
server: HTTPS only**. You implement it with Security Group Tags instead of addresses: R1 classifies users, the link to
R2 carries the tag, and R2 enforces the matrix before traffic reaches the server.

| SGT | Name | Members |
|---|---|---|
| 2 | TrustSec_Devices | Network devices (link policy) |
| 10 | Employees | 10.0.10.0/24 |
| 20 | Contractors | 10.0.11.0/24 |
| 30 | Web_Servers | 10.0.30.10 |

| Source ↓ / Destination → | 30 Web_Servers |
|---|---|
| 10 Employees | EMP-TO-WEB (80, 443, ICMP) |
| 20 Contractors | CON-TO-WEB (443 only) |

## 3. Required Devices

| Device | Role | Suggested image | Qty |
|---|---|---|---|
| R1 | Classification, inline tagging | Catalyst 8000V 17.x | 1 |
| R2 | Inline tagging, SGACL enforcement | Catalyst 8000V 17.x | 1 |
| EMP | Employee | Ubuntu 22.04/24.04 with `curl`, `nmap` (free) | 1 |
| CON | Contractor | Ubuntu 22.04/24.04 with `curl`, `nmap` (free) | 1 |
| SRV | Web server | Ubuntu 22.04/24.04 with nginx (80 + self-signed 443) and sshd (free) | 1 |

TrustSec in production runs mostly on Catalyst switches with ISE. Router support for inline tagging and SGACLs
varies by platform and release; if your virtual router rejects `cts manual` or `cts role-based enforcement`, do the
tasks as a configuration exercise and use the expected output in section 10.

## 4. Topology

```mermaid
flowchart LR
    EMP["EMP 10.0.10.10<br/>SGT 10"] -- "Gi2" --- R1["R1<br/>classify: sgt-map<br/>Gi1 cts manual"]
    CON["CON 10.0.11.10<br/>SGT 20"] -- "Gi3" --- R1
    R1 -- "Gi1 10.255.0.1 — CMD 0x8909 — 10.255.0.2 Gi1" --- R2["R2<br/>SGACL enforcement<br/>(egress to SGT 30)"]
    R2 -- "Gi2" --- SRV["SRV 10.0.30.10<br/>SGT 30"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 |
|---|---|---|
| R1 | Gi1 / Gi2 / Gi3 | 10.255.0.1/30, 10.0.10.1/24, 10.0.11.1/24 |
| R2 | Gi1 / Gi2 | 10.255.0.2/30, 10.0.30.1/24 |
| EMP | eth0 | 10.0.10.10/24 gw 10.0.10.1 |
| CON | eth0 | 10.0.11.10/24 gw 10.0.11.1 |
| SRV | eth0 | 10.0.30.10/24 gw 10.0.30.1 |

## 6. VLAN Table

Not applicable — routed interfaces. (On a Catalyst access switch you would use `cts role-based sgt-map vlan-list` or 802.1X/MAB-assigned SGTs.)

## 7. Configuration Files

| Device | File |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |

## 8. Implementation Steps

**Task 1 — Baseline.** Configure addressing and OSPF only (no `cts` lines). From EMP and CON:
`curl -s http://10.0.30.10`, `curl -sk https://10.0.30.10`, `ssh 10.0.30.10`, `ping 10.0.30.10` — everything works.
Write the IP ACL you would need on R2 for the policy and list what breaks when 10.0.11.0/24 is renumbered.

**Task 2 — Classification.**

```text
R1(config)# cts role-based sgt-map 10.0.10.0/24 sgt 10
R1(config)# cts role-based sgt-map 10.0.11.0/24 sgt 20
R2(config)# cts role-based sgt-map 10.0.30.10 sgt 30
```

Verify `show cts role-based sgt-map all` on both routers (source: CLI). In ISE terms this is an "IP-SGT static
mapping"; with 802.1X/MAB the authorization result would carry the SGT instead.

**Task 3 — Inline propagation.** Configure `cts manual` with `policy static sgt 2 trusted` and `propagate sgt` on
Gi1 of **both** routers (configure both sides within a short window — a one-sided link drops traffic, see Fault A).
Verify: `show cts interface GigabitEthernet1` (mode MANUAL, propagate SGT enabled, peer SGT 2, trusted).

Capture on the R1–R2 link while EMP pings SRV: the frames carry EtherType 0x8909 (Cisco Meta Data) with option
`SGT: 10`; CON's traffic carries `SGT: 20`. Alternatively use Embedded Packet Capture on R2:

```text
R2# monitor capture CAP interface GigabitEthernet1 in match ipv4 any host 10.0.30.10
R2# monitor capture CAP start
R2# monitor capture CAP stop
R2# show monitor capture CAP buffer detailed
R2# no monitor capture CAP
```

**Task 4 — Policy and enforcement.** On R2 create the two role-based ACLs, bind them in the matrix with
`cts role-based permissions from 10 to 30 ...` and `from 20 to 30 ...`, then `cts role-based enforcement`.
Verify `show cts role-based permissions` and `show cts rbacl`.

**Task 5 — Prove the matrix.**

| From | Test | Expected |
|---|---|---|
| EMP | `curl -s http://10.0.30.10` / `curl -sk https://10.0.30.10` / `ping -c2 10.0.30.10` | all succeed |
| EMP | `ssh -o ConnectTimeout=5 10.0.30.10` | blocked (deny ip log) |
| CON | `curl -sk https://10.0.30.10` | succeeds |
| CON | `curl -s -m5 http://10.0.30.10` / `ping -c2 10.0.30.10` | blocked |

After each test: `show cts role-based counters` on R2 — SW-Denied/HW-Denied and Permitted counters per cell.

**Task 6 — Readdress without touching the policy.** Move CON to 10.0.12.0/24 (R1 Gi3 and CON), update only the
classification (`no cts role-based sgt-map 10.0.11.0/24 sgt 20`, `cts role-based sgt-map 10.0.12.0/24 sgt 20`) and
repeat the contractor tests. The SGACLs on R2 did not change — record this as the key design benefit.

**Task 7 — Default and unknown.** Ping SRV from R1 itself (`ping 10.0.30.10 source GigabitEthernet1`): which SGT
does it carry, and which matrix cell applies? Check `show cts role-based permissions default` and discuss
"default permit with deny cells" (this lab) versus "default deny with permit cells" (Lab 14-16).

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show cts role-based sgt-map all` | R1, R2 | IP-to-SGT bindings and their source |
| `show cts interface GigabitEthernet1` | R1, R2 | Manual mode, propagation, trusted peer SGT |
| `show cts role-based permissions` | R2 | Matrix cells bound to RBACLs |
| `show cts rbacl` | R2 | RBACL contents |
| `show cts role-based counters` | R2 | Per-cell permitted/denied counts |
| Wireshark on R1–R2 link (`cmd`) | Link | SGT carried in the CMD header |

## 10. Expected Output

Representative output:

```text
R2# show cts role-based sgt-map all
Active IPv4-SGT Bindings Information

IP Address              SGT     Source
============================================
10.0.30.10              30      CLI

IP-SGT Active Bindings Summary
============================================
Total number of CLI      bindings = 1
Total number of active   bindings = 1
```

```text
R2# show cts role-based permissions
IPv4 Role-based permissions from group 10 to group 30 (configured):
        EMP-TO-WEB
IPv4 Role-based permissions from group 20 to group 30 (configured):
        CON-TO-WEB
RBACL Monitor All for Dynamic Policies : FALSE
RBACL Monitor All for Configured Policies : FALSE
```

```text
R2# show cts role-based counters
Role-based IP Traffic Monitor Statistics
From    To      SW-Denied  HW-Denied  SW-Permitt HW-Permitt
*       *       0          0          1520       0
10      30      0          3          0          41
20      30      0          5          0          12
```

## 11. Troubleshooting Scenarios

**Fault A — R1 and R2 lose OSPF after "a small change"**

- *Break it:* `no propagate sgt` under `cts manual` on R2 Gi1 only.
- *Symptoms:* OSPF neighbour drops; ping between 10.255.0.1 and .2 fails.
- *Diagnose:* `show cts interface Gi1` on both; capture shows 0x8909 frames from R1 that R2 does not expect.
- *Fix:* inline tagging must be configured identically on both ends of the link.

**Fault B — Employees can no longer browse after enforcement is added on R1**

- *Break it:* on R1 add `cts role-based sgt-map 10.0.30.10 sgt 30`, `cts role-based enforcement` and `cts role-based permissions from 30 to 10 EMP-TO-WEB`.
- *Symptoms:* HTTP to the server fails; R1 counters show denies from 30 to 10.
- *Root cause:* SGACLs are stateless; `permit tcp dst eq 80` does not match replies whose *source* port is 80.
- *Fix:* add `permit tcp src eq 80` / `src eq 443` (or `permit tcp established` where supported) for the return direction, or enforce only towards the server.

**Fault C — Contractor tests show "*" in the counters**

- *Break it:* delete `cts role-based sgt-map 10.0.11.0/24 sgt 20` on R1.
- *Symptoms:* CON reaches everything; counters increment on the `* *` (default) row.
- *Root cause:* unclassified traffic is SGT 0 (Unknown) and falls to the default permission.
- *Fix:* restore classification; consider a default-deny policy with explicit permits for infrastructure.

## 12. Final Solution

R1 classifies employees (SGT 10) and contractors (SGT 20) and tags traffic inline towards R2; R2 classifies the web
server (SGT 30) and enforces EMP-TO-WEB and CON-TO-WEB on egress. Files: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg).

## 13. Lessons Learned

- TrustSec separates *who* (classification) from *what is allowed* (matrix); readdressing only touches classification.
- Inline tagging is hop-by-hop and both ends must agree; where hardware cannot tag, SXP carries the bindings instead (Lab 14-16).
- Enforcement happens at egress, where the destination SGT is known.
- SGACLs are stateless — design return-traffic handling deliberately.
- MACsec and TrustSec are complementary: MACsec can protect the link that carries the SGT so it cannot be forged or read.

> **ملاحظة:** في TrustSec تُكتب السياسة بين مجموعات (SGT) وليس بين عناوين IP، لذلك تغيير العناوين لا يتطلب تعديل قواعد السماح والمنع.

## 14. Cleanup and Reset

1. R1/R2: `no cts role-based enforcement`, remove `cts manual` from Gi1 on both routers at the same time, delete sgt-maps and RBACLs — or simply `write erase` + `reload` without saving.
2. Linux nodes: restore original addresses if changed in Task 6.
3. GNS3: delete or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-15-trustsec-sgt-sgacl-inline-tagging --replace`. CML: Stop → Wipe → Delete.
