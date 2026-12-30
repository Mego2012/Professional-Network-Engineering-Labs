# Lab 04-05 — Asset Inventory, Vulnerability Scanning and Monitoring Dashboards

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-04-05-assets-vulnerabilities-monitoring` |
| Track / Module | Security — CompTIA Security+ — [04 Security Operations](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 210 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation |
| Requirements | Greenbone Community Edition + Nmap, LibreNMS, Headwind MDM (optional) on Ubuntu 24.04; Python 3; earlier lab VMs as targets — all free or free evaluation |
| Exam mapping | CompTIA Security+ SY0-801 — 4.1.g, 4.2.a–f, 4.3.a–e, 4.4.a, 4.4.b, 4.4.g, 4.4.h |
| Validation status | Static review of the VM procedure. `asset_reconcile.py`, `vuln_prioritize.py` and `dashboard.py` were executed against the lab's data files while writing the lab; that output is real. Greenbone, Nmap, LibreNMS and MDM output is representative. The CVE identifiers `CVE-2099-*` are placeholders for lab findings |

> **Legal and ethics note.** Scan only the lab VMs you own. Credentialed scanning uses a dedicated, least-privilege
> scan account that you delete in the cleanup.

## 1. Objective

- Walk one asset through the **life cycle**: planning/scoping, acquisition, assignment/accounting, tracking and
  **disposal** with a sanitisation record (4.2.a–f).
- Build the inventory from **discovery** (Nmap, DHCP/IPAM) and **MDM**, and **reconcile** it with the CMDB (4.2.e, 4.1.g).
- **Identify** vulnerabilities with credentialed and non-credentialed scans, use IPAM data for scope, and know what
  CSPM and code review add (4.3.a).
- **Prioritise** by severity, known exploitation, exposure and asset criticality; plan **remediation**; **verify**
  with an authenticated rescan; write **internal and external reports**, including a disclosure policy (4.3.b–e).
- Monitor **systems, applications and infrastructure**; use an **NMS** with SNMPv3; read a **dashboard** that shows
  log-source health and alert trends (4.4.a, 4.4.b, 4.4.g, 4.4.h).

## 2. Scenario

After a merger, nobody can say how many devices Corp owns. A device that "was retired last year" still answers on the
network, phones with company mail are not encrypted, and the last vulnerability report was 400 pages that nobody
acted on. You must produce a trustworthy inventory, a short prioritised remediation plan with deadlines, proof that
fixes worked, and a dashboard the IT manager can read in one minute.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Free option |
|---|---|---|---|---|
| SCAN01 | Greenbone + Nmap | Ubuntu Server 24.04 + Greenbone Community containers | 4 / 8 GB | Yes |
| NMS01 | LibreNMS | Ubuntu Server 24.04 | 2 / 2 GB | Yes |
| MDM01 | Headwind MDM (optional) | Ubuntu Server 24.04 | 2 / 2 GB | Yes (open-source edition) |
| FW01 | Router, DHCP (dnsmasq) | Ubuntu Server 24.04 | 1 / 1 GB | Yes |
| WEB01 | Old web server (scan target) | Ubuntu Server 20.04 | 1 / 1 GB | Yes |
| LNX01 | Analyst workstation + SNMPv3 agent | Ubuntu Desktop 24.04 | 2 / 4 GB | Yes |

## 4. Topology

```mermaid
flowchart LR
    FW01["FW01 router + DHCP<br/>10.0.10.1 · 10.0.99.1 · 10.0.110.1 · 10.0.150.1 · 10.0.160.1"] === SW(("LAB-SW<br/>VLAN trunk"))
    SW --- SCAN01["SCAN01 10.0.160.40<br/>Greenbone · Nmap"]
    SW --- NMS01["NMS01 10.0.99.20<br/>LibreNMS"]
    SW --- MDM01["MDM01 10.0.110.50<br/>Headwind MDM"]
    SW --- WEB01["WEB01 10.0.150.20<br/>Ubuntu 20.04"]
    SW --- LNX01["LNX01 10.0.10.60<br/>analyst · snmpd v3"]
    SCAN01 -. "scan 10.0.0.0/16 scope from IPAM" .-> SW
    NMS01 -. "SNMPv3 161 / informs 162" .-> LNX01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway |
|---|---|---|---|
| FW01 | ens4.10 / .99 / .110 / .150 / .160 | 10.0.10.1 / 10.0.99.1 / 10.0.110.1 / 10.0.150.1 / 10.0.160.1 (/24) | — |
| SCAN01 | ens3 | 10.0.160.40/24 | 10.0.160.1 |
| NMS01 | ens3 | 10.0.99.20/24 | 10.0.99.1 |
| MDM01 | ens3 | 10.0.110.50/24 | 10.0.110.1 |
| WEB01 | ens3 | 10.0.150.20/24 | 10.0.150.1 |
| LNX01 | ens3 | 10.0.10.60/24 | 10.0.10.1 |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Hosts in this lab |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | LNX01 (+ any DHCP clients) |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | NMS01 |
| 110 | SERVERS | 10.0.110.0/24 | 10.0.110.1 | MDM01 (+ DC01, SRV-APP01 if present) |
| 150 | DMZ | 10.0.150.0/24 | 10.0.150.1 | WEB01 |
| 160 | SECOPS | 10.0.160.0/24 | 10.0.160.1 | SCAN01 |

## 7. Configuration Files

| File | Where | Purpose |
|---|---|---|
| [data/cmdb.csv](data/cmdb.csv) | — | CMDB export (owner, custodian, criticality, classification, status, end-of-life) |
| [data/discovery.csv](data/discovery.csv), [data/mdm.csv](data/mdm.csv) | — | Discovery results and MDM export to reconcile |
| [scripts/asset_reconcile.py](scripts/asset_reconcile.py) | LNX01 | Reconciliation report |
| [data/scan-findings.csv](data/scan-findings.csv), [data/rescan.csv](data/rescan.csv), [scripts/vuln_prioritize.py](scripts/vuln_prioritize.py) | LNX01 | Prioritisation, SLAs and verification |
| [data/log-sources.csv](data/log-sources.csv), [data/alerts.csv](data/alerts.csv), [scripts/dashboard.py](scripts/dashboard.py) | LNX01 | SOC dashboard |
| [configs/final/snmpd.conf](configs/final/snmpd.conf) | LNX01 | SNMPv3-only agent for the NMS |
| [configs/final/security.txt](configs/final/security.txt) | WEB01 | Responsible-disclosure contact (RFC 9116) |
| [data/disposal-record.csv](data/disposal-record.csv) | — | Disposal record to complete |

## 8. Implementation Steps

**Task 1 — Planning, acquisition and assignment of one asset (4.2.b, 4.2.c, 4.2.d)**

1. A team requests a new file server. Write five planning questions you must answer before buying (data
   classification, support period, logging/SSO/encryption support, who owns it, end-of-life and disposal cost).
2. Acquisition: list the receiving checks (approved vendor, serial numbers, tamper seals, firmware version and
   signature, vendor SBOM) and the rule "record before deploy".
3. Assignment: add the server to `data/cmdb.csv` with an asset ID, owner (a business role), custodian, criticality,
   classification and location.

**Task 2 — Discovery and reconciliation (4.2.e, 4.1.g)**

1. From SCAN01 discover every live host in the scope taken from IPAM/DHCP (FW01's `dnsmasq` leases file is your IPAM
   here): `sudo nmap -sn 10.0.10.0/24 10.0.30.0/24 10.0.110.0/24 10.0.150.0/24 -oX discovery.xml` and a light service
   scan `sudo nmap -sS -sV --top-ports 100 -iL live.txt -oX services.xml`.
2. Export MDM devices (Headwind MDM *Devices → Export*) or use `data/mdm.csv`.
3. Run `python3 scripts/asset_reconcile.py data/cmdb.csv data/discovery.csv data/mdm.csv` and write one action per
   finding: who owns it, what happens next (quarantine the rogue device, investigate OLD-FS01, upgrade or isolate EOL
   systems, push MDM compliance policy: encryption + passcode, block jailbroken devices with conditional access).
4. In Headwind MDM (optional) create a configuration that requires a passcode and encryption, and try a **remote lock**
   on the test device.

**Task 3 — Disposal (4.2.f)**

1. OLD-FS01 must really be retired. Complete `data/disposal-record.csv`: method (**purge** with `hdparm`/`nvme
   sanitize` or **destroy** by a certified vendor), standard (NIST SP 800-88), people, date, certificate number.
2. List the records to update: CMDB status, DNS, AD computer object, monitoring, backup jobs, firewall rules, licences.
3. Check legal hold first: data under hold must not be destroyed.

**Task 4 — Vulnerability identification (4.3.a)**

1. In Greenbone create targets for 10.0.110.0/24 and 10.0.150.20 and two tasks: one **without** credentials and one
   **with** an SSH key for a dedicated `scansvc` user (sudo only for read-only commands) and SMB credentials for Windows.
2. Compare the two reports: count of findings, and the local package findings that only the credentialed scan sees.
3. Note what scanning cannot see and where it comes from: **CSPM** for cloud configuration (for example Prowler
   against an optional free-tier account), **source code review** and SAST for your own code (lab 04-03).

**Task 5 — Prioritise, remediate, verify (4.3.b, 4.3.c, 4.3.d)**

1. `python3 scripts/vuln_prioritize.py data/scan-findings.csv data/cmdb.csv` and explain why F-04 (known exploited) is
   above F-03 (higher CVSS).
2. Challenge the formula: F-07 (default printer credentials) lands at P3 because the printer is "low" criticality —
   would you override it? (Yes: trivial to exploit, a foothold on the network; raise it and record why.)
3. Remediate in the lab: on WEB01 disable TLS 1.0/1.1 in nginx (`ssl_protocols TLSv1.2 TLSv1.3;`) and update OpenSSH;
   on DC01 disable the Print Spooler (`Stop-Service Spooler; Set-Service Spooler -StartupType Disabled`); for
   OLD-FS01 there is no patch path — compensating control: isolate it until disposal.
4. Verify: `python3 scripts/vuln_prioritize.py data/scan-findings.csv data/cmdb.csv --rescan data/rescan.csv` and then a
   real authenticated Greenbone rescan. Why are F-04 and F-06 **not** verified?

**Task 6 — Reporting (4.3.e)**

1. Internal: one page for the IT manager (counts by priority, overdue items, two decisions needed) and a task list per owner.
2. External: install `configs/final/security.txt` at `/.well-known/security.txt` on WEB01; write a five-line
   disclosure policy (scope, how to report, response time, safe-harbour statement, no public disclosure before fix or
   90 days). Discuss when a **bug bounty** makes sense (enough triage capacity, mature patching).

**Task 7 — Monitoring, NMS and dashboard (4.4.a, 4.4.b, 4.4.g, 4.4.h)**

1. LNX01: install `snmpd`, apply `configs/final/snmpd.conf`, create the SNMPv3 user (the command prompts for the
   passphrases). Test from NMS01: `snmpwalk -v3 -l authPriv -u nms01 -a SHA-256 -A '<auth>' -x AES -X '<priv>' 10.0.10.60 system`.
2. In LibreNMS add LNX01 (SNMPv3 authPriv) and FW01; look at interface graphs, add an alert rule "device down" and
   "interface errors > 0".
3. `python3 scripts/dashboard.py data/log-sources.csv data/alerts.csv` — classify each source as systems, application
   or infrastructure, and explain the two non-OK lines.
4. Name the activities you performed in this lab: log aggregation, alerting, scanning, archiving, reporting, alert tuning.

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | New asset in the CMDB with owner, custodian, classification and criticality | `cmdb.csv` |
| 2 | Reconciliation lists the rogue device, OLD-FS01, two EOL systems and two non-compliant phones, each with an action | Script output + your notes |
| 3 | Disposal record complete with method, standard, certificate and updated systems | `disposal-record.csv` |
| 4 | Credentialed scan reports more (local) findings than the non-credentialed scan | Greenbone report comparison |
| 5 | Prioritised list with due dates; your override of F-07 documented | Script output, notes |
| 6 | Rescan shows fixed items; unauthenticated "fixes" flagged as not verified | Script output, Greenbone delta report |
| 7 | `security.txt` served; LibreNMS polls LNX01 over SNMPv3; dashboard explained | `curl`, LibreNMS, notes |

## 10. Expected Output

Real output while writing the lab:

```text
$ python3 scripts/asset_reconcile.py data/cmdb.csv data/discovery.csv data/mdm.csv
DISPOSAL-FAILURE  OLD-FS01      marked decommissioned but still on the network
ROGUE/UNMANAGED   10.0.10.77    mac de:ad:be:ef:10:77 ports 22;8080 (Linux 5.x (Raspberry Pi?)) not in CMDB
END-OF-LIFE       WEB01         Ubuntu 20.04 end of vendor support 2025-05-31
END-OF-LIFE       CL01          Windows 11 Pro 23H2 end of vendor support 2025-11-11
MDM-NONCOMPLIANT  PH-ASMITH     no passcode, no check-in for 27 days (OS iOS 16.7)
MDM-UNKNOWN       PH-UNKNOWN1   enrolled by M. Lee but not in CMDB (BYOD? procurement bypass?)
MDM-NONCOMPLIANT  PH-UNKNOWN1   not encrypted, jailbroken/rooted (OS Android 12)

9 CMDB records, 8 discovered, 3 MDM devices -> 7 findings

$ python3 scripts/vuln_prioritize.py data/scan-findings.csv data/cmdb.csv --rescan data/rescan.csv
id    host       CVSS KEV EPSS crit   score prio due        title
F-04  OLD-FS01    8.1 yes 0.97 high    12.1 P1   2027-01-05 SMBv1 enabled / EternalBlue class (lab finding)
F-05  DC01        7.8 yes 0.90 high    11.7 P1   2027-01-05 Print Spooler running on domain controller
F-06  CL01        8.8 yes 0.60 medium   8.8 P1   2027-01-05 Browser two versions behind (lab finding)
      note: scan of CL01 was NOT authenticated - results may be incomplete
F-03  SRV-APP01   9.8 no  0.02 high    14.7 P1   2027-01-05 Outdated web framework with RCE (lab finding)
F-01  WEB01       8.1 no  0.40 medium  12.1 P1   2027-01-05 OpenSSH regreSSHion race condition (lab finding)
F-02  WEB01       5.3 no  0.00 medium   7.9 P2   2027-01-28 TLS 1.0/1.1 enabled
F-07  PRN01       9.8 no  0.10 low      6.9 P3   2027-03-29 Default admin credentials on printer web UI
F-08  LNX01       7.8 no  0.05 low      5.5 P3   2027-03-29 Kernel local privilege escalation (lab finding)

verification after remediation window:
  F-01: VERIFIED FIXED
  F-02: VERIFIED FIXED
  F-03: STILL OPEN
  F-04: NOT VERIFIED - finding disappeared but the rescan failed to authenticate
  F-05: VERIFIED FIXED
  F-06: NOT VERIFIED - finding disappeared but the rescan failed to authenticate
  F-07: VERIFIED FIXED
  F-08: STILL OPEN

$ python3 scripts/dashboard.py data/log-sources.csv data/alerts.csv
=== Log-source health ===
  [systems       ] DC01 Security log        48210/24h  OK
  [systems       ] SRV-APP01 auth.log        1220/24h  OK
  [application   ] WEB01 nginx access       90412/24h  OK
  [application   ] WEB01 nginx error          880/24h  SPIKE x9.8 -> investigate
  [infrastructure] FW01 nftables           310554/24h  OK
  [infrastructure] ASW1 syslog                 35/24h  SILENT 478 min -> check forwarder/device
  [infrastructure] LibreNMS SNMP traps         12/24h  OK

=== Alerts per day (H=high, M=medium; each # = 2 alerts) ===
  2026-12-23  H  4 ##    M 31 ###############        low 210
  ...
  2026-12-29  H  6 ###   M 40 ####################   low 240

  high today 6 vs 6-day average 4.0 -> within trend
```

Representative scanner and NMS output:

```text
$ sudo nmap -sn 10.0.10.0/24 | grep -E "report|MAC"
Nmap scan report for lnx01.corp.example.com (10.0.10.60)
Nmap scan report for 10.0.10.77
MAC Address: DE:AD:BE:EF:10:77 (Unknown)

Greenbone report summary (10.0.150.20):   unauthenticated: High 1  Medium 3  Low 2
                                           authenticated:   High 4  Medium 11 Low 6

$ snmpwalk -v3 -l authPriv -u nms01 -a SHA-256 -A '...' -x AES -X '...' 10.0.10.60 sysName.0
SNMPv2-MIB::sysName.0 = STRING: lnx01
```

## 11. Troubleshooting Scenarios

| # | Fault to inject | Symptom |
|---|---|---|
| T1 | Scan credentials for `scansvc` wrong in Greenbone | Report much shorter than expected; "SSH login failed" in the log; findings appear "fixed" |
| T2 | Scan target list built from the CMDB only | The rogue device 10.0.10.77 is never scanned |
| T3 | `snmpd.conf` keeps `rocommunity public` from the default file | NMS works with v2c; SNMP community visible in clear text in a capture |
| T4 | Reconciliation keyed on hostname instead of MAC | The rogue device (no DNS name) disappears from the report |
| T5 | Dashboard silence threshold set to 24 h | ASW1 has been silent for 8 hours and the dashboard says OK |

<details><summary>Answer key</summary>

| # | Diagnosis | Root cause | Fix / lesson |
|---|---|---|---|
| T1 | Greenbone "Host Details → Authentication" shows failure | Credentialed scan failed silently | Monitor scan authentication results; never close findings on an unauthenticated rescan |
| T2 | Compare target list with DHCP leases/IPAM | Scope came from the inventory being checked | Scope from IPAM/DHCP/discovery, not only from the CMDB |
| T3 | `grep community /etc/snmp/snmpd.conf`, tshark on UDP 161 | Insecure default left enabled | Remove v1/v2c; SNMPv3 authPriv only; restrict by source |
| T4 | Read the script's join key | Weak identifier | Use stable identifiers (MAC, serial, agent ID) and several sources |
| T5 | Change `SILENT_MINUTES` back, re-run | Threshold too loose for a critical source | Per-source silence thresholds based on normal volume |

</details>

## 12. Final Solution

The inventory now has an owner for every asset and is reconciled from three independent sources; the rogue device is
quarantined, OLD-FS01 is isolated until a documented purge/destroy, EOL systems have upgrade tickets, and MDM blocks
unencrypted, passcode-less or rooted phones. Vulnerabilities are ranked by exploitation, exposure and asset value with
deadlines; fixes count only after an authenticated rescan; the IT manager gets one page, owners get task lists, and
researchers find `security.txt`. LibreNMS polls devices with SNMPv3, and the dashboard flags silent sources and spikes.
Files: [scripts](scripts), [data](data), [configs/final](configs/final).

## 13. Lessons Learned

- An inventory is a reconciliation, not a spreadsheet: compare discovery, agents/MDM and the CMDB continuously.
- Disposal is a security step: sanitise to a standard, get a certificate, and remove the asset from every system.
- Credentialed scans see far more; failed authentication creates false "fixed" results.
- Prioritise with context (exploitation, exposure, asset value), and let analysts override a formula with a reason.
- A dashboard should drive an action; silence from a log source is itself an alert.

## 14. Cleanup and Reset

1. SCAN01: delete the Greenbone tasks, targets and the `scansvc` credentials; on targets `sudo userdel -r scansvc`.
2. NMS01: remove LNX01 and FW01 from LibreNMS; on LNX01 `sudo apt purge snmpd` and delete `/var/lib/snmp/snmpd.conf`.
3. MDM01: unenrol the test device and delete the configuration.
4. WEB01: remove `/.well-known/security.txt` (or keep the clean checkpoint).
5. Revert your edits to the CSV files with `git checkout -- data/` if you repeat the lab.
