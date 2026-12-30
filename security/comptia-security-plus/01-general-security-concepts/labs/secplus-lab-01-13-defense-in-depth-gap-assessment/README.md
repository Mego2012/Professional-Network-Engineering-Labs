# Lab 01-13 — Defense-in-Depth and Zero Trust Gap Assessment: Control Categories, Types, Compensating Controls and AAA

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-01-13-defense-in-depth-gap-assessment` |
| Track / Module | Security — CompTIA Security+ — [01 General Security Concepts](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation or physical lab hosts |
| Requirements | Python 3.10+ with PyYAML (free); one Ubuntu Server 24.04 LTS VM (free) for the just-in-time privilege exercise |
| Exam mapping | CompTIA Security+ SY0-801 — 1.1 (1.1.a, 1.1.b, 1.1.c) |
| Validation status | `did_assess.py` was executed on both estate files (Python 3.13) and `jit_grant.sh` passed ShellCheck while writing the lab; assessment output is real. The JIT grant on Ubuntu is static review with representative output |

## 1. Objective

- Assess three critical assets for **defense in depth**: layers covered, and **control types** (preventive,
  detective, corrective, deterring, directive, compensating) across **categories** (technical, managerial,
  operational, physical) (1.1.b, 1.1.c).
- Distinguish controls that exist on paper (untested backups, unreviewed logs) from working controls.
- Judge a **compensating control** correctly: which gap it covers, who accepted the residual risk.
- Apply **Zero Trust principles** and **AAA**: remove implicit trust by network location, shared accounts
  (non-repudiation), standing privilege (least privilege), single-factor authentication (1.1.a).
- Produce a prioritised target state and implement one control (just-in-time admin) on a Linux server.

## 2. Scenario

A clinic group (synthetic) is preparing for a regulator's inspection. The CISO asks for a gap assessment of three
critical assets — the patient-records database, an imaging workstation whose vendor forbids endpoint security
software, and e-mail — and a target state that a board can understand. The control inventory collected by the IT
team is in `data/estate.yaml`.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| ASSESS01 | Any OS with Python 3 + PyYAML | Runs the assessment | Yes |
| DB01 | Ubuntu Server 24.04 VM | Stand-in for the database server; JIT admin exercise | Yes |

## 4. Topology

```mermaid
flowchart TB
    subgraph Clinic["Clinic LAN (as found: flat, implicit trust)"]
      IW["imaging-workstation<br/>shared 'radiology' account<br/>no EDR (vendor lock)"]
      PC["staff PCs"]
    end
    subgraph DC["Server VLAN 100"]
      DB["patient-records-db<br/>shared 'dbadmin', 6 standing admins"]
      PACS["PACS"]
    end
    Cloud["E-mail (SSO, MFA,<br/>conditional access)"]
    PC --> DB
    IW --> PACS
    PC --> Cloud
```

## 5. IP Addressing Table

| Asset / network | Address | Notes |
|---|---|---|
| Clinic LAN | 10.1.10.0/24 | Staff PCs, imaging workstation 10.1.10.40 |
| Server VLAN 100 | 10.1.100.0/24 | DB01 10.1.100.10, PACS 10.1.100.20 |
| Management | 10.1.99.0/24 | PAM jump host 10.1.99.5 (target state) |

## 6. VLAN Table

| VLAN | Name | Subnet | Notes |
|---|---|---|---|
| 10 | CLINIC | 10.1.10.0/24 | As found: imaging workstation shares it with staff PCs |
| 41 | IMAGING | 10.1.41.0/24 | Target: microsegment, allow list to PACS only |
| 99 | MGMT | 10.1.99.0/24 | Target: admin access only via jump host |
| 100 | SERVERS | 10.1.100.0/24 | Database, PACS |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/estate.yaml](data/estate.yaml) | As-found control inventory |
| [data/estate-target.yaml](data/estate-target.yaml) | Reference target state (open after Task 4) |
| [scripts/did_assess.py](scripts/did_assess.py) | Layer, type, paper-control, compensating-control and Zero Trust/AAA checks |
| [scripts/jit_grant.sh](scripts/jit_grant.sh) | Just-in-time group membership with automatic revocation |

## 8. Implementation Steps

**Task 1 — Manual assessment first.** Draw a table per asset: layer × type. Mark empty cells. Then run:

```bash
pip install pyyaml
python3 scripts/did_assess.py data/estate.yaml
```

Compare your table with the tool. The tool counts; you judge. For example it cannot tell whether the e-mail
gateway is tuned, or whether 2 standing admins on the imaging workstation are justified.

**Task 2 — Paper controls.** For each "never tested" / "never reviewed" finding, write the operational control
that turns it into a working control (monthly restore test with evidence; daily SIEM review or alert rules with
an owner) and its category/type (operational, detective/corrective).

**Task 3 — The compensating control.** The imaging vendor forbids EDR. "Vendor-locked OS" is a *constraint*, not a
control. The isolation VLAN is a reasonable *compensating* control only if: the gap is documented (no malware
detection/prevention on the host), the residual risk is accepted by an accountable owner, and something detects
what the missing control would have detected (a network sensor). Write that risk acceptance in three sentences.

**Task 4 — Zero Trust and AAA.** For each access finding name the principle and the fix:

| Finding | Principle | Fix |
|---|---|---|
| Shared `dbadmin`, `radiology` accounts | Accountability, non-repudiation (AAA accounting) | Named accounts, badge/kiosk SSO, PAM broker |
| 6 standing DB admins | Least privilege | Just-in-time elevation with approval and expiry |
| "Anything in VLAN 100 may connect" | Never trust the network location; verify explicitly | Service identity (mTLS), host firewall allow list, jump host |
| No MFA | Verify explicitly (strong authentication) | MFA for admin and remote access |

Write your own `my-target.yaml` and iterate until every asset scores ≥ 80; then compare with
`data/estate-target.yaml`.

**Task 5 — Implement JIT on DB01.**

```bash
sudo groupadd dbadmins
echo '%dbadmins ALL=(postgres) /usr/bin/psql' | sudo tee /etc/sudoers.d/dbadmins && sudo chmod 440 /etc/sudoers.d/dbadmins
sudo visudo -cf /etc/sudoers.d/dbadmins
sudo adduser --disabled-password --gecos '' amira
sudo bash scripts/jit_grant.sh amira 1 CHG-2027-0042
id amira; systemctl list-timers 'jit-revoke-*'; journalctl -t jit-grant -n 5
```

After the timer fires (or `systemctl start` the transient service to test), `id amira` no longer shows `dbadmins`.

**Task 6 — Board summary.** One page: top five risks, the target controls by category/type, and which CIA property
each protects.

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Your manual table identifies the same empty layers/types as the tool, plus at least two judgement findings the tool cannot make | Notes |
| 2 | Each paper control has an operational control with owner and frequency | Task 2 |
| 3 | Risk acceptance for the compensating control names gap, owner and detective substitute | Task 3 |
| 4 | Your target estate scores ≥ 80 for every asset | `did_assess.py my-target.yaml` exit 0 |
| 5 | JIT membership appears, is logged with the ticket and disappears automatically | `id`, `journalctl -t jit-grant` |

## 10. Expected Output

Real output — as found:

```text
$ python3 scripts/did_assess.py data/estate.yaml
patient-records-db  score 30/100  layers: policy, host, data
   - no control on layer(s): identity, network
   - 'Nightly backup' never tested - corrective on paper only
   - 'Database audit log' collected but never reviewed - no real detection/accounting
   - shared account(s) ['dbadmin'] - no individual accountability / non-repudiation
   - 6 standing admins - use just-in-time elevation (least privilege)
   - implicit trust by network location ('anything in VLAN 100 may connect') - Zero Trust: verify every request
   - no MFA for access - authentication relies on one factor
imaging-workstation  score 10/100  layers: physical, network, host
   - no control on layer(s): identity, data
   - no detective control
   - no corrective control
   - 'Vendor-locked OS (no EDR allowed)' is a constraint, not a control (no type)
   - 'Isolation VLAN with allow list' compensating control without documented gap/risk acceptance
   - shared account(s) ['radiology'] - no individual accountability / non-repudiation
   - implicit trust by network location ('flat clinic LAN') - Zero Trust: verify every request
   - no MFA for access - authentication relies on one factor
   - availability is a priority but no corrective/recovery control exists
email  score 90/100  layers: policy, people, network, host, identity, data
   - 3 standing admins - use just-in-time elevation (least privilege)

Lowest asset score: 10 (target >= 80 for every critical asset)
```

Real output — reference target:

```text
$ python3 scripts/did_assess.py data/estate-target.yaml
patient-records-db  score 100/100  layers: policy, network, host, identity, data
imaging-workstation  score 100/100  layers: physical, network, host, identity, data
email  score 100/100  layers: policy, people, network, host, identity, data

Lowest asset score: 100 (target >= 80 for every critical asset)
```

Representative DB01 output:

```text
$ sudo bash scripts/jit_grant.sh amira 1 CHG-2027-0042
granted dbadmins to amira for 1h (ticket CHG-2027-0042); see: systemctl list-timers 'jit-revoke-*'
$ journalctl -t jit-grant -n 2
Jan 20 10:02:11 db01 jit-grant[4120]: GRANT user=amira group=dbadmins hours=1 ticket=CHG-2027-0042 by=admin
Jan 20 11:02:11 db01 jit-grant[4188]: REVOKE user=amira ticket=CHG-2027-0042
```

## 11. Troubleshooting Scenarios

| # | Situation | Question |
|---|---|---|
| F1 | A reviewer proposes to raise the imaging score by adding "Vendor-locked OS" as a preventive control | Is that valid? |
| F2 | The database audit log is enabled but nobody reads it | What type of control is it really? |
| F3 | JIT is in place but `dbadmin` (shared) still exists "for emergencies" | What does that do to non-repudiation, and what is the right break-glass design? |
| F4 | `jit_grant.sh` grants, but the user keeps rights after the timer because they never logged out | Why, and how is it handled? |
| F5 | The score is 100 but backups are tested on a different system than production | What does the tool miss? |

<details><summary>Answer key</summary>

| # | Answer |
|---|---|
| F1 | No — a restriction is not a control. Score improvements must come from controls that act (prevent, detect, correct) |
| F2 | Collected logs without review are not detection; accounting needs review/alerting with an owner |
| F3 | A shared account destroys individual accountability. Break-glass: sealed named emergency accounts, credentials in a vault with dual control, every use alerted and reviewed |
| F4 | Group membership is read at login; existing sessions keep the old groups. The revoke step sends HUP to the user's sshd sessions (forcing logout); sudo also re-checks group membership on each call |
| F5 | Tools check declared attributes; assessors must sample evidence (restore logs, review tickets) |

</details>

## 12. Final Solution

[data/estate-target.yaml](data/estate-target.yaml) is one defensible target: named and JIT admin access with MFA,
host-firewall allow lists instead of network-location trust, working detective controls with review, tested
recovery, and a documented compensating control (microsegment + network sensor + accepted risk) for the
imaging workstation. JIT is demonstrated with [scripts/jit_grant.sh](scripts/jit_grant.sh).

## 13. Lessons Learned

- Defense in depth is measured per asset, across layers **and** types: three preventive controls in one layer
  are not depth.
- Untested and unreviewed controls are the most common audit findings.
- A compensating control needs a documented gap, an owner's acceptance, and a detective substitute.
- Zero Trust removes implicit trust (network location, standing rights, shared identities) — every request is
  verified and attributable.

## 14. Cleanup and Reset

On DB01 (or revert the snapshot):

```bash
sudo systemctl stop 'jit-revoke-*' 2>/dev/null; sudo deluser --remove-home amira
sudo rm -f /etc/sudoers.d/dbadmins; sudo groupdel dbadmins
```

Delete `my-target.yaml` from ASSESS01.
