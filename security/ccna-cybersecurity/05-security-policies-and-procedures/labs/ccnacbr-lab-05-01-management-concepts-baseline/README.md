# Lab 05-01 — Management Concepts Baseline: Assets, Configuration, MDM, Patching and Vulnerabilities

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-05-01-management-concepts-baseline` |
| Track / Module | Security — CCNA Cybersecurity — [05 Security Policies and Procedures](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | Any OS with Python 3.10+; optional Ubuntu VM on VirtualBox, VMware Workstation, Hyper-V, GNS3 or CML |
| Requirements | Python 3 (standard library); optional Ubuntu Server 24.04 with nmap — all free |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 5.1.a, 5.1.b, 5.1.c, 5.1.d, 5.1.e |
| Validation status | Static review — `mgmt_review.py` was run on the bundled synthetic data (output in section 10); the optional VM collection steps were not executed |

## 1. Objective

- Explain what each of the five management disciplines in objective 5.1 delivers to a SOC analyst.
- Reconcile an active discovery sweep with a CMDB and classify differences (unknown, missing, retired-but-alive, unmanaged).
- Detect configuration drift by comparing effective settings with a golden baseline.
- Decide whether mobile devices meet an MDM compliance policy.
- Measure patch delivery against a severity-based SLA.
- Rank vulnerability findings by contextual risk instead of raw CVSS, and explain when to override the ranking.

## 2. Scenario

Harbor Health Partners (fictional) runs two clinics. A new SOC analyst keeps getting alerts for
hosts nobody can name, and the incident team cannot tell which servers hold patient data. The
CISO asks you to produce one baseline review that shows, for the five management disciplines, where
the organisation stands today. Every input is an export from the real tools (CMDB, an nmap sweep,
`sshd -T`, the MDM console, the patch tool, the vulnerability scanner). In this lab the exports are
synthetic files in [`data/`](data/).

## 3. Required Devices

| Device | Role | Suggested image | Licence | Qty |
|---|---|---|---|---|
| SOC01 | Analyst workstation | Any OS with Python 3.10+ (Ubuntu 24.04 desktop suggested) | Free | 1 |
| SRV01 (optional) | Real target for the collection commands in Task 6 | Ubuntu Server 24.04 LTS | Free | 0–1 |
| LAB-NET | Isolated segment | Hypervisor internal network | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    SOC01["SOC01 analyst<br/>172.20.99.10<br/>Python 3, nmap"] --- N(("LAB-NET<br/>172.20.99.0/24"))
    SRV01["SRV01 optional target<br/>172.20.99.20<br/>OpenSSH, apt"] --- N
```

The synthetic data describes the clinic network (users 172.20.10.0/24, servers 172.20.20.0/24,
regulated zone 172.20.30.0/24). Only the two lab VMs above are built.

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| SOC01 | ens3 | 172.20.99.10/24 | Analyst |
| SRV01 | ens3 | 172.20.99.20/24 | Optional collection target |

## 6. VLAN Table

Not applicable — one isolated segment; the clinic VLANs exist only in the synthetic data.

## 7. Configuration Files

| File | Source it imitates | Discipline |
|---|---|---|
| [data/cmdb-assets.csv](data/cmdb-assets.csv) | CMDB export (owner, criticality, data class, management tool, status) | Asset |
| [data/discovered-hosts.csv](data/discovered-hosts.csv) | `nmap -sn` + top-port sweep with MAC/hostname | Asset |
| [data/configs/sshd-baseline.conf](data/configs/sshd-baseline.conf) | Golden baseline HH-LNX-SSH v3 | Configuration |
| [data/configs/sshd-web01-running.conf](data/configs/sshd-web01-running.conf), [sshd-pay01-running.conf](data/configs/sshd-pay01-running.conf) | `sshd -T` from two servers | Configuration |
| [data/mdm-devices.csv](data/mdm-devices.csv) | MDM compliance export | Mobile device |
| [data/patch-status.csv](data/patch-status.csv) | Patch tool report (release and install dates) | Patch |
| [data/vuln-findings.csv](data/vuln-findings.csv) | Scanner export (synthetic `LABV-` ids, CVSS base) | Vulnerability |
| [scripts/mgmt_review.py](scripts/mgmt_review.py) | Report generator | All five |

## 8. Implementation Steps

**Task 1 — Read the policy values.** Open `scripts/mgmt_review.py` and note the lab policy constants:
patch SLA (critical 14 days, high 30, medium 60, low 90), criticality weights (1.5/1.25/1.0/0.75) and
the MDM check-in limit (14 days). These are *project* values chosen for the lab, not a standard; your
organisation's policy sets its own.

**Task 2 — Asset management (5.1.a).**

1. Compare the two asset files by hand first: `cut -d, -f3,2,10 data/cmdb-assets.csv` and `cut -d, -f1,3 data/discovered-hosts.csv`.
2. Run `python3 scripts/mgmt_review.py --data data --as-of 2026-12-28` and read section 1.
3. For each finding, write the owner and the action: *unknown* → identify by MAC OUI and switch port, quarantine or enrol; *zombie* → decommission properly (data wiped, DNS/firewall rules removed); *unmanaged* → assign to a management tool or isolate.

**Task 3 — Configuration management (5.1.b).**

1. Read section 2. `web01` allows passwords and six attempts; `pay01` allows root key log-in and has no `AllowGroups`.
2. For each drift line decide: unauthorised change (incident?) or undocumented approved change (update the baseline through change control). Without a change ticket the default answer is "treat as unauthorised and restore".
3. Write the remediation for web01 as a drop-in file: `/etc/ssh/sshd_config.d/10-baseline.conf` with `PasswordAuthentication no` and `MaxAuthTries 3`, then `sudo sshd -t && sudo systemctl reload ssh`.

**Task 4 — Mobile device management (5.1.c).** Read section 3. For each non-compliant device pick the MDM
action: block corporate e-mail/app access (conditional access), require passcode, retire or selectively
wipe corporate data. M-205 is rooted *and* holds PHI — selective wipe and block until re-enrolled.

**Task 5 — Patch and vulnerability management (5.1.d, 5.1.e).**

1. Section 4: list every OVERDUE line. Note that `ehr-db01` (critical asset, PHI) is 44 days behind a high-severity update.
2. Section 5: the ranking puts `LABV-001` first (exploit public, internet facing) although its patch is still "within SLA" in section 4. Explain why vulnerability management must be able to *accelerate* a patch.
3. `LABV-004` (default credentials on the printer, CVSS 9.8) ranks fifth because the asset is "low". Decide whether to override: default credentials are trivial to use and the printer is unmanaged — most analysts would raise it. Record the override and the reason.

**Task 6 — Optional: collect real data from SRV01.**

```bash
nmap -sn 172.20.99.0/24 -oG - | awk '/Up$/{print $2}'          # asset discovery (lab subnet only)
sudo nmap -sS --top-ports 100 172.20.99.20                      # services per asset
sudo sshd -T | grep -Ei '^(permitrootlogin|passwordauthentication|maxauthtries|allowgroups)'
apt list --upgradable 2>/dev/null | head                         # missing patches
```

Write the sshd values into a new `data/configs/sshd-srv01-running.conf` (one `Key value` per line) and
re-run the script: SRV01 now appears in section 2.

## 9. Verification

| Check | How | Proves |
|---|---|---|
| Asset classes | Section 1 lists exactly 1 unknown, 1 zombie, 1 unmanaged host | Discovery/CMDB reconciliation (5.1.a) |
| Drift | Section 2 shows two drift items on each server | Baseline comparison (5.1.b) |
| MDM | Four non-compliant devices, each with a chosen action | Compliance enforcement (5.1.c) |
| Patching | Four OVERDUE updates identified with owners | SLA measurement (5.1.d) |
| Vulnerability | Ranked list plus one documented override | Contextual prioritisation (5.1.e) |

## 10. Expected Output

Actual output of `python3 scripts/mgmt_review.py --data data --as-of 2026-12-28` on the bundled data:

```text
== 1. Asset management (discovery vs CMDB) ==
  UNKNOWN   172.20.30.77    raspberrypi  ports 22;8080 first seen 2026-12-14
  UNMANAGED 172.20.10.250   print01      no configuration/patch tool owns it
  ZOMBIE    172.20.20.99    old-ftp01    retired in CMDB but still on the network
== 2. Configuration management (sshd drift vs baseline HH-LNX-SSH v3) ==
  pay01    DRIFT (2)
           permitrootlogin: baseline 'no' running 'prohibit-password'
           allowgroups: baseline 'ssh-admins' running '<absent>'
  web01    DRIFT (2)
           passwordauthentication: baseline 'no' running 'yes'
           maxauthtries: baseline '3' running '6'
== 3. Mobile device management (stale check-in > 14 days) ==
  M-201 iOS      data=phi       compliant
  M-202 Android  data=phi       compliant
  M-203 Android  data=internal  NON-COMPLIANT: OS 12 < 14
  M-204 iOS      data=email     NON-COMPLIANT: no passcode
  M-205 Android  data=phi       NON-COMPLIANT: not encrypted, rooted/jailbroken
  M-206 iOS      data=email     NON-COMPLIANT: OS 17.5 < 18.0, last check-in 59 days ago
== 4. Patch management (SLA: critical 14d, high 30d, medium 60d) ==
  dc01      LAB-WIN-2026-11                    installed after  3d (ok)
  dc01      LAB-WIN-2026-12                    missing for 19d (OVERDUE)
  web01     openssl-lab-3.0.13-0ubuntu3.6      installed after  1d (ok)
  web01     nginx-lab-1.24.0-2ubuntu7.3        missing for 27d (pending, within SLA)
  ehr-db01  postgresql-lab-16.6                missing for 44d (OVERDUE)
  pay01     openssh-lab-9.6p1-3ubuntu13.9      installed after  1d (ok)
  file01    LAB-WIN-2026-11                    missing for 47d (OVERDUE)
  ws-0141   LAB-WIN-2026-12                    installed after  3d (ok)
  ws-0142   LAB-WIN-2026-12                    missing for 19d (OVERDUE)
== 5. Vulnerability management (risk = CVSS x criticality + exploit + exposure) ==
  #1 11.38  LABV-001 web01     (high    ) cvss 7.5  Outdated nginx build with known request-smuggling flaw (lab finding)
  #2  9.85  LABV-003 pay01     (critical) cvss 5.9  TLS 1.0 enabled on payment API (lab finding)
  #3   9.8  LABV-006 ws-0142   (medium  ) cvss 8.8  Missing December cumulative update (lab finding)
  #4  9.75  LABV-002 ehr-db01  (critical) cvss 6.5  Database server accepts unencrypted client connections (lab finding)
  #5  8.35  LABV-004 print01   (low     ) cvss 9.8  Printer web console default administrator credentials (lab finding)
  #6   6.3  LABV-005 file01    (medium  ) cvss 5.3  SMB signing not required (lab finding)
```

Representative output of the optional Task 6 on SRV01 (values depend on your image):

```text
$ sudo sshd -T | grep -Ei '^(permitrootlogin|passwordauthentication|maxauthtries)'
permitrootlogin without-password
maxauthtries 6
passwordauthentication yes
```

## 11. Troubleshooting Scenarios

**Fault A — `KeyError: 'raspberrypi'` style crash in section 5.** A finding references a host that is not in
the CMDB. *Inject:* add a line `LABV-007,raspberrypi,...` to `vuln-findings.csv`. *Symptom:* traceback in
`vuln_section`. *Root cause:* vulnerability management depends on asset management — an unknown asset has
no criticality. *Fix:* enrol the asset in the CMDB first (or treat unknown as `high` until classified).

**Fault B — drift shows every key as different.** *Inject:* paste raw `sshd -T` output (lowercase keys,
e.g. `permitrootlogin no`) into a running file and change the baseline keys' case. *Symptom:* section 2
reports eight drift items. *Root cause:* comparison of mismatched formats. The script lower-cases keys,
but values such as `without-password` vs `prohibit-password` are synonyms in OpenSSH. *Fix:* normalise both
sides from the same command, and document accepted synonyms.

**Fault C — every patch shows OVERDUE.** *Symptom:* all pending lines overdue. *Root cause:* `--as-of`
omitted, so today's date is used. *Fix:* pass the assessment date used by the report.

## 12. Final Solution

A one-page baseline with: three asset exceptions and their owners, four drift items with a restore
plan, four MDM actions (block, require passcode, selective wipe, retire), four overdue patches with
due dates, and a ranked vulnerability list with one documented override (LABV-004 raised). The
complete logic is in [scripts/mgmt_review.py](scripts/mgmt_review.py).

## 13. Lessons Learned

- Asset management comes first: you cannot patch, configure, protect or even triage what you have not inventoried.
- Configuration management turns "secure" into a measurable baseline; drift is either an incident or a missing change record.
- MDM enforces the same baseline idea on devices the company does not physically control.
- Patch management measures *time*; vulnerability management decides *priority*. They feed each other.
- Contextual scoring is a tool, not an oracle — record when and why a human overrides it.

## 14. Cleanup and Reset

1. Delete any files you added (`data/configs/sshd-srv01-running.conf`, edited CSV lines from the faults): `git checkout -- data/` restores the originals.
2. On SRV01 remove any drop-in you created (`sudo rm /etc/ssh/sshd_config.d/10-baseline.conf && sudo systemctl reload ssh`) or revert the VM checkpoint.
3. Shut down or delete SRV01 and the internal network if you will not repeat the lab.
