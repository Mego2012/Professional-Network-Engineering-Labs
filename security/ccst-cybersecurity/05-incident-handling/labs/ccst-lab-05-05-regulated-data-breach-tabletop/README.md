# Lab 05-05 — Regulated Data Breach Tabletop with a Live Containment Inject

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-05-05-regulated-data-breach-tabletop` |
| Track / Module | Security — CCST Cybersecurity — [05 Incident Handling](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V |
| Requirements | Lab 05-02 documents and `notify_deadlines.py`; Windows 11 Enterprise evaluation + Ubuntu Server 24.04 VMs for the live inject; 3–6 participants |
| Exam mapping | CCST Cybersecurity 100-160 — 5.3, 5.4 |
| Validation status | Static review — deadline values below were produced by running `notify_deadlines.py` here; isolation scripts not executed in a live lab |

> **Not legal advice.** The tabletop uses simplified notification rules for training.

## 1. Objective

- Exercise an incident response plan through all four NIST SP 800-61 phases with realistic, time-pressured injects.
- Decide which compliance frameworks (GDPR, HIPAA, PCI DSS, FERPA, FISMA) a breach triggers, who must be notified, by when and with what content.
- Perform a real containment action (network isolation that preserves volatile evidence) on lab VMs and record its exact time.
- Produce a decision log, notification drafts and an after-action report with owned, dated improvements.

## 2. Scenario

See [facilitator-pack.md](data/facilitator-pack.md): a university-affiliated clinic finds a
compromised billing PC, lateral movement to a research server run for a federal agency, and an
upload of patient letters and student-nurse records. Card fraud reports and a journalist follow.

## 3. Required Devices

| Device | Role | Suggested image | Qty |
|---|---|---|---|
| CL01 | Billing PC (containment target) | Windows 11 Enterprise evaluation | 1 |
| LNX01 | Research/grant server (containment target) | Ubuntu Server 24.04 LTS | 1 |
| IR workstation | Remains reachable after isolation (10.0.110.50) | Any VM, e.g. FOR01 from lab 05-03 | 1 |
| Room / video call | Tabletop | Whiteboard or shared document | 1 |

## 4. Topology

```mermaid
flowchart LR
    FOR01["IR workstation<br/>10.0.110.50"] --- N(("IR-NET<br/>10.0.110.0/24"))
    CL01["CL01 billing PC<br/>10.0.110.21"] --- N
    LNX01["LNX01 research server<br/>10.0.110.31"] --- N
    N -. "after isolation: only 10.0.110.50 allowed" .- FOR01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| CL01 | Ethernet | 10.0.110.21/24 | Billing PC |
| LNX01 | ens3 | 10.0.110.31/24 | Research server |
| FOR01 | ens3 | 10.0.110.50/24 | IR workstation (allowed during isolation) |

## 6. VLAN Table

Not applicable — one isolated segment; in production isolation might instead move the port to a quarantine VLAN.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/facilitator-pack.md](data/facilitator-pack.md) | Setting, roles, rules, 9 injects, facts |
| [data/decision-log-and-notification-templates.md](data/decision-log-and-notification-templates.md) | Decision log and notification drafts |
| [scripts/Invoke-LabHostIsolation.ps1](scripts/Invoke-LabHostIsolation.ps1) | Windows isolation (`-WhatIf`, `-Release`) |
| [scripts/isolate-linux-host.sh](scripts/isolate-linux-host.sh) | Linux isolation with nftables |
| `../ccst-lab-05-02-ir-plan-and-compliance-basics/scripts/notify_deadlines.py` | Deadline calculator |

## 8. Implementation Steps

**Task 1 — Set up (15 min)**

1. Assign roles; the scribe opens the decision log. Everyone opens their lab 05-02 policy, plan and procedures.
2. Technical lead pre-tests isolation with `-WhatIf` on CL01: `.\Invoke-LabHostIsolation.ps1 -AllowAddress 10.0.110.50 -WhatIf`.
3. Facilitator explains the rules: cite the plan section or record "plan gap"; all times in UTC.

**Task 2 — Preparation and detection (injects 0–2, 40 min; 5.4)**

1. Inject 0: list what must already exist (contacts, retainer, jump kit, out-of-band chat, log retention). Note gaps.
2. Inject 1: classify the two alerts (precursor vs indicator), severity, who is called, open the incident record. Record the **discovery** decision.
3. Inject 2: scope widens to the research server. The privacy/legal role checks the FISMA flow-down in the agency contract and the **1-hour** reporting expectation from the agency SOC's identification time.

**Task 3 — Live containment (inject 3, 20 min; 5.4)**

1. CL01 (elevated): `.\Invoke-LabHostIsolation.ps1 -AllowAddress 10.0.110.50`.
2. LNX01: `sudo bash scripts/isolate-linux-host.sh isolate 10.0.110.50`.
3. From FOR01: `ping 10.0.110.21` and `ssh` to LNX01 succeed; from any other VM they fail. Record exact times in the log.
4. Discuss the NIST containment criteria: why isolate rather than power off (volatile evidence), effect on billing (availability), how long containment can last.

**Task 4 — Scope and compliance (injects 4–6, 50 min; 5.3)**

1. Map affected data to frameworks: PHI → HIPAA; EU residents' data → GDPR; student-nurse records → FERPA (university is data owner; check agreement and state law); research participants → FISMA reporting through the agency; cards → PCI DSS.
2. Compute deadlines with the script (discovery Day 1 = 2026-12-21):
   ```bash
   S=../ccst-lab-05-02-ir-plan-and-compliance-basics/scripts/notify_deadlines.py
   python3 $S --discovered 2026-12-21T11:00:00+00:00 --frameworks gdpr hipaa ferpa --hipaa-individuals 4800 --hipaa-max-state 3100
   python3 $S --discovered 2026-12-21T09:15:00+00:00 --frameworks fisma
   python3 $S --discovered 2026-12-21T13:00:00+00:00 --frameworks pci
   ```
3. Draft notifications A–E from the templates. Legal role checks each against the required content.
4. Inject 6: communications role writes a three-sentence holding statement; nobody else talks to media.

**Task 5 — Eradication and recovery (inject 7, 20 min; 5.4)**

1. Decide the conditions to release isolation (malware removed, credentials reset, patched, monitoring in place). Then release:
   `.\Invoke-LabHostIsolation.ps1 -Release` and `sudo bash scripts/isolate-linux-host.sh release`.
2. Write the message to the partner university as data owner.

**Task 6 — Post-incident activity (inject 8, 35 min; 5.4)**

Hold a lessons-learned meeting and write a one-page after-action report: timeline, what worked,
what did not, plan gaps, **5 improvements each with owner and due date**, metrics (time to
detect, escalate, contain), evidence retention decision.

## 9. Verification

| Check | Evidence | Proves |
|---|---|---|
| Life cycle | Decision log rows tagged by phase, each citing a plan section or "plan gap" | NIST 800-61 phases (5.4) |
| Containment | Isolation timestamps, reachability tests before/after | Containment (5.4) |
| Compliance | Framework map + script outputs + five drafts | Reporting and notification (5.3) |
| Improvement | After-action report with owners/dates | Post-incident activity (5.4) |

## 10. Expected Output

Deadline calculations (produced by running the script here):

```text
Discovery (UTC): 2026-12-21T11:00:00+00:00   -- training aid, not legal advice
GDPR     Supervisory authority (Art. 33)                                2026-12-24T11:00:00+00:00
HIPAA    Affected individuals (no later than)                           2027-02-19T11:00:00+00:00
HIPAA    HHS Secretary (>= 500 individuals)                             2027-02-19T11:00:00+00:00
HIPAA    Prominent media in the state (> 500 residents)                 2027-02-19T11:00:00+00:00
FERPA    No fixed federal deadline                                      check state breach law and institutional policy; record the disclosure
GDPR     Data subjects if high risk (Art. 34)                           without undue delay (no fixed time)
FISMA    CISA / US-CERT (1 h from identification)                       2026-12-21T10:15:00+00:00
PCI DSS  Acquirer and card brands (planning value 24 h; check contract) 2026-12-22T13:00:00+00:00
```

Note that the FISMA deadline (10:15) falls **before** the PHI discovery (11:00) — the team must
report to the agency while scope is still unclear, and update later.

Representative isolation output:

```text
PS> .\Invoke-LabHostIsolation.ps1 -AllowAddress 10.0.110.50
Isolated CL01 at 2026-12-21T09:31:12.0000000Z; only 10.0.110.50 allowed
lnx01$ sudo bash scripts/isolate-linux-host.sh isolate 10.0.110.50
2026-12-21T09:32:40Z isolated; only 10.0.110.50 allowed
```

## 11. Troubleshooting Scenarios

**Fault A — after isolation the IR workstation also loses access to CL01** — `-AllowAddress` mistyped, or a third-party firewall overrides Windows Firewall. Check `Get-NetFirewallRule -Group LAB-IR-ISOLATION`; use the VM console (out-of-band) to fix — that is why consoles belong in preparation.

**Fault B — LNX01 SSH session drops when isolating from a non-allowed host** — expected: only the IR address is allowed. Use the hypervisor console and `isolate-linux-host.sh release`.

**Fault C — the team stalls on "is this a breach yet?"** — the facilitator asks: "what would make you certain, and what do you do while you find out?" Record the awareness time with its reason.

## 12. Final Solution

Decision log covering all injects with phase tags, timed isolation and release of both VMs,
framework map, deadline outputs, five notification drafts, a holding statement and a one-page
after-action report with five owned improvements.

## 13. Lessons Learned

- Several frameworks can apply to one incident, each with its own recipient, content and clock.
- The earliest deadline may expire before you know the full scope — report what you know and update.
- Isolation that keeps the host running preserves evidence; powering off destroys it.
- A plan is proven only by exercising it; every "plan gap" is a preparation task.
- Communications discipline (one voice, legal review) prevents a second incident.

## 14. Cleanup and Reset

Release isolation on both VMs if not done (task 5), verify reachability, and archive the decision log and drafts with the lab 05-02 documents.
