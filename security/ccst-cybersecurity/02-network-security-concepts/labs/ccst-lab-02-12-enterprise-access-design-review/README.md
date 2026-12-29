# Lab 02-12 — Enterprise Secure-Access Design Review: Zone Policy, Rule-Base Audit, VPN and NAC Decisions

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-02-12-enterprise-access-design-review` |
| Track / Module | Security — CCST Cybersecurity — [02 Basic Network Security Concepts](../../README.md) |
| Level | 3 Advanced — review a flawed design and a messy firewall rule base, then defend your decisions |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | Any workstation (VirtualBox/Hyper-V/VMware VM or physical PC) with Python 3.10+ |
| Requirements | Python 3.10+ (standard library only), a spreadsheet editor and a text editor — free |
| Exam mapping | CCST Cybersecurity 100-160 — 2.5 |
| Validation status | **Executed here:** `scripts/rulebase_audit.py` on both CSV files (outputs in section 10) and `ruff check`. Design judgements are the author's; there is no single official answer |

## 1. Objective

- Compare a **current firewall rule base** with a **target zone policy** and find what is wrong: any-any rules,
  shadowed and redundant rules, low-trust to high-trust access, unused and ownerless rules.
- Use a script to automate the mechanical part of a rule-base review and recognise what a script cannot judge.
- Review a **secure-access design** (remote-access VPN, site-to-site VPN, NAC, guest access, logging) and find the
  seeded flaws.
- Write **decision records** that justify each control with least privilege, defence in depth, residual risk and a
  measurable verification.
- Produce a remediated rule base that implements the target policy and passes the audit.

## 2. Scenario

*Corp Example* (600 staff, three sites, 250 remote workers, 40 contractors) is replacing its firewall and VPN. The
network team wrote a design draft and wants to migrate the old rule base "1:1". As the security reviewer you must
approve or reject the design. You have the old rule base export with 90-day hit counters, the target zone policy
signed off by management, and the draft design.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| ANALYST01 | Review workstation | Any OS with Python 3.10+ (e.g. Ubuntu 24.04 Desktop VM) | 1 |

Optional: verify single rules on the segmented campus of Lab 02-07 in GNS3/EVE-NG/CML.

## 4. Topology

Logical zone model under review:

```mermaid
flowchart LR
    OUT["OUTSIDE<br/>trust 0"] --> FW{{"Firewall<br/>first-match rule base"}}
    GUEST["GUEST 10.0.30.0/24<br/>trust 1"] --> FW
    IOT["IOT 10.0.40.0/24<br/>trust 1"] --> FW
    DMZ["DMZ 172.16.50.0/24<br/>trust 2"] --> FW
    VPN["VPN pool 10.200.0.0/22<br/>trust 3"] --> FW
    USERS["USERS 10.0.10.0/23<br/>trust 3"] --> FW
    FW --> SRV["SERVERS 10.0.120.0/24<br/>trust 4"]
    FW --> MGMT["MGMT 10.0.99.0/24<br/>trust 5"]
```

## 5. IP Addressing Table

| Zone | Prefix | Key hosts |
|---|---|---|
| USERS | 10.0.10.0/23 | — |
| GUEST | 10.0.30.0/24 | — |
| IOT | 10.0.40.0/24 | Cameras, badge readers |
| MGMT | 10.0.99.0/24 | Jump hosts 10.0.99.10–11 |
| SERVERS | 10.0.120.0/24 | File 10.0.120.20, ERP .30, vendor app .40, DNS .53, DB .60 |
| DMZ | 172.16.50.0/24 | Web 172.16.50.10, proxy 172.16.50.20 |
| VPN | 10.200.0.0/22 | Admin pool 10.200.3.0/24 |
| OUTSIDE | any | Public resolver 198.51.100.53 |

## 6. VLAN Table

| VLAN | Zone | Assigned by (target design) |
|---|---|---|
| 10–11 | USERS | 802.1X EAP-TLS (machine + user certificate) |
| 30 | GUEST | Guest SSID / failed or unknown wired devices |
| 40 | IOT | MAB with profiling, per-device-type ACL |
| 99 | MGMT | Static, jump hosts only |
| 120 | SERVERS | Static, data centre |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/current-rulebase.csv](data/current-rulebase.csv) | Current rule base, 22 rules with hit counters |
| [data/zone-policy-target.csv](data/zone-policy-target.csv) | Approved target zone policy |
| [data/proposed-design.md](data/proposed-design.md) | Draft design to review (contains seeded flaws) |
| [data/decision-record-template.md](data/decision-record-template.md) | Template for your decisions |
| [data/remediated-rulebase.csv](data/remediated-rulebase.csv) | Reference answer — open only after task 4 |
| [scripts/rulebase_audit.py](scripts/rulebase_audit.py) | Rule-base analyser (any-any, shadowed, redundant, conflict, low-to-high, broad, unused, no owner) |

## 8. Implementation Steps

### Task 1 — Manual review first (40 min)

Read the 22 rules top-down as the firewall does (first match). Without the script, mark every rule: keep, change,
delete, or ask the owner. Note the time it took — the point of task 2.

### Task 2 — Automated audit

```bash
python3 scripts/rulebase_audit.py data/current-rulebase.csv --csv findings.csv
```

Compare the script's findings with your manual list. Which of your findings did the script miss, and why? (Hint:
compare every rule with the **target policy** — the script knows trust levels, not business intent.)

### Task 3 — Design review

Review [data/proposed-design.md](data/proposed-design.md) item by item (A1–D1). For each item write *accept*,
*accept with change*, or *reject*, with the security reason. Not every item is flawed.

### Task 4 — Remediated rule base

Write your own remediated rule base (same CSV format) that implements the target policy. Rules: no any-any, every
rule has an owner and justification, explicit final deny with logging, admins only via jump host, vendors only via
VPN. Run the audit on it until it reports **0 high and 0 medium** findings. Then compare with
[data/remediated-rulebase.csv](data/remediated-rulebase.csv).

### Task 5 — Decision records

Write at least four decision records with the template: remote-access VPN (tunnel mode, MFA, pools), site-to-site
VPN (authentication method), NAC (802.1X/MAB/fallback VLAN), and firewall rule lifecycle (review cadence, expiry of
temporary rules, logging retention).

### Task 6 — Presentation

Prepare a one-page summary for management: top 5 risks today, decisions, effort, and what residual risk they accept.

## 9. Verification

| Check | How | Expected |
|---|---|---|
| Audit of the current rule base | `rulebase_audit.py data/current-rulebase.csv` | 6 high, 3 medium, 9 low (section 10) |
| Your remediated rule base | `rulebase_audit.py <yours>.csv; echo $?` | 0 high, 0 medium, exit code 0 |
| Target coverage | Each row of `zone-policy-target.csv` maps to ≥ 1 rule or to the final deny | 15/15 rows mapped |
| Design review | Your table for A1–D1 vs the answer key | ≥ 7 of the 8 flawed items (A1–A3, B2, B4, C1, C2, D1) found, A4 not rejected |

### Success criteria (measurable)

- [ ] Your remediated rule base: 0 high / 0 medium findings, no any-any, owner and justification on 100 % of rules.
- [ ] Rule 14 (guest → internal DNS) identified even though the script does not flag it.
- [ ] ≥ 7 of 8 seeded design flaws found; A4 accepted (optionally improved).
- [ ] ≥ 4 decision records, each with residual risk and a measurable verification.

## 10. Expected Output

Executed here — current rule base:

```text
rules: 22   findings: 18

sev    rule  name                    finding      detail
HIGH   7     temp-vendor-rdp         LOW-TO-HIGH  OUTSIDE -> SERVERS with a risky service
HIGH   11    dmz-to-servers-any      LOW-TO-HIGH  DMZ -> SERVERS with any service
HIGH   18    vpn-users-ssh           LOW-TO-HIGH  VPN -> SERVERS with a risky service
HIGH   20    iot-to-users            LOW-TO-HIGH  IOT -> USERS with any service
HIGH   21    any-any-cleanup         ANY-ANY      permits everything - remove or replace with explicit rules
HIGH   22    default-deny            SHADOWED     fully covered by rule 21 (any-any-cleanup, permit)
MEDIUM 1     mgmt-to-all             BROAD        MGMT may reach any destination on any service
MEDIUM 13    guest-internet          BROAD        GUEST may reach any destination on any service
MEDIUM 15    users-internet          BROAD        USERS may reach any destination on any service
LOW    5     users-to-erp            REDUNDANT    fully covered by rule 3 (users-to-servers-web, permit)
LOW    5     users-to-erp            UNUSED       0 hits in 90 days
LOW    7     temp-vendor-rdp         NO-OWNER     owner or business justification missing
LOW    11    dmz-to-servers-any      NO-OWNER     owner or business justification missing
LOW    12    block-dmz-to-internal   UNUSED       0 hits in 90 days
LOW    16    users-internet-web      REDUNDANT    fully covered by rule 15 (users-internet, permit)
LOW    16    users-internet-web      UNUSED       0 hits in 90 days
LOW    20    iot-to-users            NO-OWNER     owner or business justification missing
LOW    21    any-any-cleanup         NO-OWNER     owner or business justification missing

summary: 6 high, 3 medium, 9 low   hygiene score 19/100
```

Executed here — reference remediated rule base:

```text
rules: 20   findings: 0
...
summary: 0 high, 0 medium, 0 low   hygiene score 100/100
```

## 11. Troubleshooting Scenarios

The "faults" in this lab are seeded flaws in the rule base and the design. Find them before opening the key.

| # | Where | Hint |
|---|---|---|
| F1 | Rules 21/22 | What does the last line of a first-match list really do here? |
| F2 | Rules 11/12 | Why does the DMZ isolation rule have 0 hits? |
| F3 | Rule 14 | Compare with the target policy for GUEST |
| F4 | Rules 7 and 18 | Who reaches servers, from where, with what authentication? |
| F5 | Design A1–A3 | Remote access |
| F6 | Design B2, B4 | NAC fallback and guest access |
| F7 | Design C1, C2, D1 | Lifecycle and logging |

<details><summary>Answer key</summary>

**F1** — Rule 21 `any-any-cleanup` permits everything that was not matched before, so the explicit `default-deny`
(22) can never match (SHADOWED). The firewall is effectively default-allow; 99 120 hits in 90 days show real traffic
relies on it. Fix: analyse those hits (logs) and create specific rules, then delete 21.

**F2** — Rule 11 (`DMZ → SERVERS any`, "troubleshooting 2022", no owner) permits the DMZ into the servers before the
isolation rule 12 is reached; 12 has 0 hits because the part of the traffic that matters is already permitted.
A compromised web server can reach every server. Fix: delete 11; keep only `dmz-web-to-db` above the deny.

**F3** — `guest-dns-internal` lets untrusted guests query the internal DNS server: internal names are disclosed and
the DNS server is exposed to guest devices. The script does not flag it (single host, one service). Fix: guests use a
public resolver (target policy). Lesson: tools check structure; humans check intent.

**F4** — Rule 7 publishes RDP from the Internet to a server for a "temporary" 2023 vendor — no owner, still used
(1 120 hits): a top ransomware entry point. Rule 18 lets every VPN user SSH to all servers. Fix: vendors via VPN with
MFA and time-limited accounts; SSH only from the VPN-ADMINS pool to the jump host.

**F5** — A1: contractors share the staff profile and the pool may reach **any port** on all servers — violates least
privilege; use separate profiles/pools per group, permit per service, consider full tunnel for unmanaged contractor
devices. A2: VPN without MFA — password spraying/phishing gives network access; MFA is a precondition. A3: the VPN
concentrator's inside interface in the USERS VLAN mixes untrusted remote traffic with users and bypasses the
firewall; terminate VPN in its own zone (VPN) behind the firewall. A4 is reasonable (IKEv2, AES-GCM, ECDH groups);
an improvement is certificate authentication instead of PSKs — accept, optionally with change.

**F6** — B2: unknown devices falling back to MAB and landing in USERS means anyone with a cable gets internal
access — NAC fails open. Unknown/failed → guest or remediation VLAN. B4: open guest SSID — use OWE (Enhanced Open) or
WPA3-SAE with a rotating passphrase plus captive portal; and no internal DNS (see F3). B1 and B3 are acceptable
(B3 needs per-VLAN ACLs because MACs can be spoofed).

**F7** — C1: migrating 1:1 copies every flaw above into the new firewall; clean up first. C2: rule review "when
someone complains" — define a cadence (e.g. quarterly), owners, expiry dates for temporary rules. D1: 7 days of logs
on the device itself — too short for investigations and lost if the firewall is compromised; send to a SIEM/syslog
with a retention matching policy (often 90+ days online).

</details>

## 12. Final Solution

[data/remediated-rulebase.csv](data/remediated-rulebase.csv) implements the target policy in 20 rules: management
only from jump hosts, staff web via proxy, per-service access to servers, the DMZ isolated except web → database,
guests and IoT to the Internet only, vendors and admins only through VPN with MFA (admins to the jump host), and an
explicit logged default deny. The design is approved with changes: separate VPN profiles and pools with MFA, VPN in
its own zone, NAC fallback to the guest VLAN, OWE/WPA3 guest Wi-Fi with public DNS, a rule lifecycle and central log
retention.

## 13. Lessons Learned

- A firewall rule base is code: review it top-down, test it, give every rule an owner and an expiry.
- Any-any, temporary rules and "troubleshooting" rules are where real breaches start.
- Scripts find structural problems quickly; only comparison with the approved policy finds intent problems.
- A VPN or NAC design is secure only if its failure and fallback paths are secure too.

## 14. Cleanup and Reset

1. Delete `findings.csv` and your own draft files, or move them into your portfolio folder.
2. The data files are read-only inputs; restore them with `git checkout -- data/` if you edited them.
