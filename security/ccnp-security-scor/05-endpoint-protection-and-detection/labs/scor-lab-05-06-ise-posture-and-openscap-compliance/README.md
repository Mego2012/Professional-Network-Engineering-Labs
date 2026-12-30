# Lab 05-06 — Endpoint Posture Assessment: ISE Posture and OpenSCAP

| Item | Value |
|---|---|
| Lab ID | `scor-lab-05-06-ise-posture-and-openscap-compliance` |
| Track / Module | Security — CCNP Security SCOR — [05 Endpoint Protection and Detection](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | VMware Workstation, VirtualBox or GNS3 |
| Requirements | Ubuntu 24.04 + OpenSCAP + SCAP Security Guide, Python 3 + pytest (free); optional ISE 3.x evaluation, Secure Client with ISE Posture, Windows 11 evaluation |
| Exam mapping | CCNP Security SCOR 350-701 v2.0 — 5.3, 5.2 |
| Validation status | Static review — `summarize_xccdf.py` and its tests were run here on synthetic XCCDF results (section 10 is real output); `run_posture.sh` passed shellcheck but was not run; ISE steps were written from documentation |

## 1. Objective

- Explain the posture flow end to end: **authenticate → posture Unknown → client provisioning → assessment →
  Compliant / NonCompliant → Change of Authorization → final access**, and where MDM compliance fits.
- Configure the ISE posture objects: **conditions**, **requirements** (with **remediation**), **posture policy**,
  **client provisioning**, **general settings** (grace period, reassessment, default status), and the **authorization
  rules** that use posture status.
- Run a free posture assessment with **OpenSCAP**: evaluate a profile, enforce mandatory rules, remediate, re-assess.
- Troubleshoot posture faults that stop users from ever becoming compliant.

**Success criteria (measurable):** `pytest -q` prints `3 passed`; on EP-LNX `run_posture.sh <profile>` reports
`posture: NonCompliant` with the failed mandatory rules, and after `--remediate` (or manual fixes) `posture: Compliant`
with exit code 0; your ISE design table (task 2) has one requirement per mandatory rule with a remediation and an
authorization rule for each posture status.

## 2. Scenario

Corp's inventory (lab 05-02) showed many laptops without a firewall, with root SSH login, and no integrity tooling.
Security wants network access to depend on compliance: compliant laptops get full access, non-compliant ones get a
remediation-only network for a grace period. You design the ISE posture policy and prove the checks with OpenSCAP on
a Linux endpoint (the Windows path uses Secure Client's ISE Posture module).

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| EP-LNX | Endpoint assessed with OpenSCAP | Ubuntu 24.04 + openscap-scanner + SSG | Yes | 1 |
| WIN-EP | Optional ISE posture endpoint | Windows 11 evaluation + Secure Client (ISE Posture module) | Evaluation | 0–1 |
| ISE | Optional policy server | Cisco ISE 3.x evaluation (90-day eval licence) | Evaluation only | 0–1 |

## 4. Topology

```mermaid
sequenceDiagram
    participant E as Endpoint (Secure Client ISE Posture)
    participant S as Switch (802.1X/MAB, module 06)
    participant I as Cisco ISE
    E->>S: 802.1X / MAB
    S->>I: RADIUS Access-Request
    I-->>S: Access-Accept: posture Unknown -> redirect URL + redirect ACL (+ limited dACL)
    E->>I: client provisioning portal (download Secure Client + posture/compliance modules)
    E->>I: posture discovery + assessment against requirements
    I->>I: posture policy: requirements met?
    I->>S: RADIUS CoA (reauthenticate)
    S->>I: Access-Request
    I-->>S: Access-Accept: Compliant -> full access dACL / VLAN; NonCompliant -> remediation dACL
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| EP-LNX | eth0 | 10.0.10.71/24 | Linux endpoint |
| WIN-EP | eth0 | 10.0.10.72/24 | Windows endpoint (optional) |
| ISE | GigabitEthernet0 | 10.0.10.30/24 | policy server (optional) |

## 6. VLAN Table

Not applicable here — enforcement on switches (VLAN/dACL) is built in module 06 (lab 06-07); this lab is the endpoint
and policy side.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/mandatory-rules.txt](configs/mandatory-rules.txt) | Mandatory posture rules (SSG rule IDs) |
| [scripts/run_posture.sh](scripts/run_posture.sh) | OpenSCAP evaluation/remediation wrapper |
| [scripts/summarize_xccdf.py](scripts/summarize_xccdf.py), [scripts/test_summarize_xccdf.py](scripts/test_summarize_xccdf.py) | Results → posture verdict, tests |
| [data/results-before.xml](data/results-before.xml), [data/results-after.xml](data/results-after.xml) | Synthetic trimmed results for the tests |

## 8. Implementation Steps

**Task 1 — Posture vocabulary.**

| ISE object | Meaning | OpenSCAP analogue |
|---|---|---|
| Condition | One check: file, registry, application, service, anti-malware (installed/definitions), patch management, disk encryption, firewall, compound conditions | XCCDF rule's OVAL check |
| Requirement | Conditions + OS + compliance module + **remediation** (AV definition update, launch program, link, file distribution, message, Windows update) | rule + `--remediate` fix |
| Posture policy | Which requirements apply to which identity group / OS / other conditions; mandatory, optional or audit | profile + tailoring + mandatory list |
| Client provisioning | Which Secure Client version, posture/compliance module and profile each OS receives | installing openscap + SSG |
| Posture status | Unknown, NonCompliant, Compliant (session attribute) | summariser verdict |
| General settings | remediation timer, grace period, reassessment interval, default status for non-agent devices | re-run schedule |

**Task 2 — Design (fill for Corp, then build in ISE if you have it).**

| Requirement | Condition(s) | Remediation | Policy |
|---|---|---|---|
| REQ-FIREWALL | Firewall product enabled (Windows) / `package_ufw_installed` (Linux) | message + link to self-service | mandatory, all employees |
| REQ-AV | Anti-malware installed and definitions ≤ 2 days | AV definition update | mandatory |
| REQ-DISK | Disk encryption on system volume | message | mandatory |
| REQ-PATCH | Patch management up to date | Windows update | optional (warn) first month |

ISE GUI (3.x): **Work Centers > Posture > Policy Elements** (conditions, remediation actions, requirements); **Work
Centers > Posture > Posture Policy**; **Work Centers > Posture > Client Provisioning** (resources: Secure Client package,
compliance module, posture profile; client provisioning policy per OS); **Work Centers > Posture > Settings** (general
settings, reassessment, grace period). Labels can differ by release; check the ISE admin guide.

**Task 3 — Authorization rules (Policy Sets > your set > Authorization Policy).**

| Rule | Condition | Result |
|---|---|---|
| Posture-Unknown | `Session:PostureStatus EQUALS Unknown` AND employee | redirect to client provisioning portal + redirect ACL on the switch + limited dACL |
| Posture-NonCompliant | `Session:PostureStatus EQUALS NonCompliant` | remediation dACL (DNS, DHCP, ISE, remediation servers) |
| Posture-Compliant | `Session:PostureStatus EQUALS Compliant` | full-access dACL / employee VLAN |

MDM integration fits beside this: for mobile devices ISE can ask an integrated MDM whether the device is registered and
compliant (`MDM:DeviceRegisterStatus`, `MDM:DeviceCompliantStatus` style attributes) instead of running an agent.

**Task 4 — OpenSCAP on EP-LNX.**

```bash
sudo apt install openscap-scanner        # and the SCAP Security Guide content for Ubuntu 24.04
oscap info /usr/share/xml/scap/ssg/content/ssg-ubuntu2404-ds.xml     # list profiles; pick a CIS level 1 workstation profile
sudo ./run_posture.sh <profile-id>                  # baseline: expect NonCompliant
sudo ./run_posture.sh <profile-id> --remediate      # or fix the four mandatory items by hand
sudo ./run_posture.sh <profile-id>                  # expect Compliant, exit 0
```

**Task 5 — Unit tests.** `cd scripts && python3 -m pytest -q`.

**Task 6 — Explain the score paradox.** The "after" result is Compliant with a score of 81.7 and one failing rule
(`partition_for_tmp`). Explain why posture uses mandatory requirements rather than a percentage, and where you would
track the non-mandatory failure (risk register / vulnerability management).

## 9. Verification

| Check | Expected |
|---|---|
| `pytest -q` | 3 passed |
| `run_posture.sh` baseline | NonCompliant, mandatory failures listed, exit code 2 |
| after remediation | Compliant, exit code 0, HTML report in `/var/tmp/posture-*` |
| ISE (optional) **Operations > RADIUS > Live Logs** | three authorizations for WIN-EP: Unknown → (CoA) → Compliant |
| ISE (optional) **Operations > Reports > Endpoints and Users > Posture Assessment by Endpoint** | requirement results |

## 10. Expected Output

Real output of the summariser on the synthetic results (captured here):

```text
$ python3 summarize_xccdf.py ../data/results-before.xml --mandatory-file ../configs/mandatory-rules.txt
rules evaluated: 7  fail=4  notapplicable=1  pass=2
score: 48.2
posture: NonCompliant
  mandatory failed: xccdf_org.ssgproject.content_rule_package_ufw_installed (fail)
  mandatory failed: xccdf_org.ssgproject.content_rule_sshd_disable_root_login (fail)
  mandatory failed: xccdf_org.ssgproject.content_rule_package_aide_installed (fail)

$ python3 summarize_xccdf.py ../data/results-after.xml --mandatory-file ../configs/mandatory-rules.txt
rules evaluated: 7  fail=1  notapplicable=1  pass=5
score: 81.7
posture: Compliant

$ python3 -m pytest -q -p no:cacheprovider
3 passed in 0.02s
```

## 11. Troubleshooting Scenarios

**Fault 1 — Endpoint stays "Unknown"; no posture window.** Causes: the redirect ACL on the switch does not match the
traffic (redirect ACL permits = redirect; HTTP must be redirectable), the client cannot reach ISE on the discovery and
portal ports, or the client provisioning policy has no match for the OS. Diagnose: Live Logs (authorization result
has `url-redirect`), `show authentication sessions interface ... details` on the switch (module 06), Secure Client
DART bundle.

**Fault 2 — Always NonCompliant although the firewall is on.** Cause: the requirement uses a condition for a different
product/OS, or the compliance module is too old to know the product. Diagnose: posture report per requirement;
update the compliance module in client provisioning. OpenSCAP equivalent: wrong rule ID in `mandatory-rules.txt` —
`summarize_xccdf.py` reports "not evaluated".

**Fault 3 — Users locked out at month start.** Cause: requirement changed from optional to mandatory with no grace
period. Fix: use grace period / audit-mode requirements first and communicate; measure with the posture report.

**Fault 4 — Compliant laptop never gets full access.** Cause: no CoA after assessment, or the authorization rule order
puts the Unknown rule first without a status condition. Diagnose: Live Logs show the posture result but no second
authorization. Fix: CoA settings and rule order (module 06, lab 06-07).

## 12. Final Solution

Posture design: four mandatory requirements with remediations, client provisioning per OS, three authorization rules
keyed on `Session:PostureStatus`, grace period for new requirements. Free assessor:
[run_posture.sh](scripts/run_posture.sh) + [summarize_xccdf.py](scripts/summarize_xccdf.py) with
[mandatory-rules.txt](configs/mandatory-rules.txt).

## 13. Lessons Learned

- Posture is a **state machine** (Unknown → assessed → CoA → enforced), not a single check.
- Requirements need remediation and communication; otherwise posture is a help-desk generator.
- Mandatory requirements decide access; scores are for risk tracking.
- MDM compliance is the agentless posture source for mobile devices.

## 14. Cleanup and Reset

1. Revert EP-LNX to its snapshot (remediation changes SSH, packages and PAM settings) and delete `/var/tmp/posture-*`.
2. ISE: remove the lab posture policy, requirements, client provisioning policy and authorization rules; delete
   WIN-EP from Context Visibility.
3. Delete `scripts/__pycache__`.
