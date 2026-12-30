# Lab 04-17 — Capstone: Major Incident Forensic Investigation and Report

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-04-17-major-incident-forensic-investigation` |
| Track / Module | Security — CompTIA Security+ — [04 Security Operations](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 420 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation (the core investigation runs on one Linux VM) |
| Requirements | Ubuntu 24.04 with e2fsprogs (`mkfs.ext4`, `debugfs`) and Python 3.10+; optional The Sleuth Kit/Autopsy and Velociraptor; `custody.py` from lab 04-12 |
| Exam mapping | CompTIA Security+ SY0-801 — 4.1.d, 4.2.f, 4.6.d, 4.7.a–h, 4.8.a–f |
| Validation status | `make_evidence.py`, `fs_timeline.py`, `super_timeline.py` and `custody.py` were **executed** while writing the lab (e2fsprogs 1.47.0, Python 3.13); that output is real. The Velociraptor hunt, Sleuth Kit comparison and the VM layer are static review |

> **Safety note.** The case is synthetic: the "web shell", "implant" and "archive" are inert text files with markers.
> Practise only on images you created; never analyse real personal data outside an authorised investigation.

## 1. Objective

- Run a full **incident response** cycle on a major incident: preparation → detection → analysis → containment →
  eradication → recovery → lessons learned (4.7.a).
- **Acquire** evidence with hashes and chain of custody; analyse an ext4 image **read-only, without mounting** (4.7.h).
- Use every relevant **data source**: file-system metadata, web and OS logs, firewall, IDS, vulnerability scan and
  volatile captures (4.8.a–e), and **parse** them into one UTC super timeline (4.8.f).
- **Orchestrate** a scoped collection across all DMZ hosts and **hunt** for the same artefacts (4.6.d, 4.7.g).
- Decide **legal hold**, **e-discovery** and **reporting** obligations, write the report and the **root cause** (4.7.f, 4.7.h).
- Plan **eradication and hardening** (4.1.d) and the **disposal** of evidence media at the end of retention (4.2.f).
- Use the case as a **simulation exercise** with roles, and identify **training** needs (4.7.b, 4.7.c, 4.7.d).

## 2. Scenario

Sunday 27 December, 15:03 UTC: the IDS reports a large outbound HTTP PUT from WEB01 (DMZ). The on-call engineer
isolated WEB01 at FW01 without shutting it down, captured the process list and connections, and took a disk image.
On Monday you lead the investigation. Leadership needs answers: how did they get in, what did they take, are they still
in, who must be told, and how do we stop it happening again.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Free option |
|---|---|---|---|---|
| DFIR01 | Forensic workstation (e2fsprogs, Python, optional TSK/Autopsy, Velociraptor) | Ubuntu Server 24.04 | 2 / 4 GB | Yes |
| WEB01 (optional) | Compromised web server (isolated) | Ubuntu Server 24.04 + nginx + PHP | 1 / 1 GB | Yes |
| DB01 (optional) | Database reached from WEB01 | Ubuntu Server 24.04 + MariaDB | 1 / 2 GB | Yes |
| FW01 (optional) | Firewall log source and containment | Ubuntu Server 24.04 (nftables) | 1 / 1 GB | Yes |

## 4. Topology

```mermaid
flowchart LR
    ATT["198.51.100.66<br/>upload + web shell"] -->|"HTTPS 443"| FW01["FW01<br/>DNAT → WEB01"]
    FW01 --- WEB01["WEB01 10.0.150.20<br/>DMZ (isolated)"]
    WEB01 -->|"3306 (allowed!)"| DB01["DB01 10.0.110.60<br/>customers table"]
    WEB01 -->|"80 beacon / upload"| C2["203.0.113.200"]
    DFIR01["DFIR01 10.0.160.50<br/>image · timeline · hunt"] -. "collection only" .-> WEB01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway |
|---|---|---|---|
| FW01 | ens4.110 / ens4.150 / ens4.160 / wan | 10.0.110.1 / 10.0.150.1 / 10.0.160.1 / 203.0.113.1 | — |
| WEB01 | ens3 | 10.0.150.20/24 | 10.0.150.1 |
| DB01 | ens3 | 10.0.110.60/24 | 10.0.110.1 |
| DFIR01 | ens3 | 10.0.160.50/24 | 10.0.160.1 |
| Jump host (legitimate admin) | — | 10.0.99.5 | — |

## 6. VLAN Table

| VLAN | Name | Subnet | Relevance |
|---|---|---|---|
| 110 | SERVERS | 10.0.110.0/24 | DB01 — reached from the DMZ on 3306 (should not be possible after lab 04-13) |
| 150 | DMZ | 10.0.150.0/24 | WEB01 |
| 160 | SECOPS | 10.0.160.0/24 | DFIR01; evidence storage |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/make_evidence.py](scripts/make_evidence.py) | Builds the evidence: `web01.img` (ext4), volatile captures, firewall/IDS logs, vulnerability scan |
| [scripts/fs_timeline.py](scripts/fs_timeline.py) | Read-only file listing with mtime/crtime from the image via `debugfs -c` |
| [scripts/super_timeline.py](scripts/super_timeline.py) | Merges file, web, auth, firewall, IDS and process evidence into one UTC timeline |
| [configs/final/velociraptor-hunt.yaml](configs/final/velociraptor-hunt.yaml) | Orchestrated scope hunt across DMZ Linux hosts with guardrails |
| [configs/final/incident-report-template.txt](configs/final/incident-report-template.txt) | Report structure |
| [../secplus-lab-04-12-ransomware-response-forensics/scripts/custody.py](../secplus-lab-04-12-ransomware-response-forensics/scripts/custody.py) | Hashing and chain of custody (re-used) |

## 8. Implementation Steps

**Task 1 — Roles and preparation (4.7.b, 4.7.c, 4.7.d)**

Assign roles for the simulation: incident lead, forensic analyst, scribe, communications, legal/privacy, system owner.
Agree the evidence location (SECOPS share with restricted access) and the decision log.

**Task 2 — Acquisition and integrity (4.7.h)**

1. `python3 scripts/make_evidence.py ./evidence` (this stands in for the on-call engineer's acquisition).
2. Hash and log: `CUSTODY_LOG=./custody-log.csv python3 ../secplus-lab-04-12-ransomware-response-forensics/scripts/custody.py acquire ./evidence --case IR-2026-051 --handler analyst-2 --out evidence.manifest`
3. Make a working copy of `web01.img` and verify that both copies have the same SHA-256 (`sha256sum`). Analyse only the copy.
4. Explain the order of volatility that the on-call engineer followed (processes and connections before disk) and
   what was lost by not capturing memory.

**Task 3 — File-system analysis without mounting (4.7.h, 4.8.e)**

1. `python3 scripts/fs_timeline.py web01-copy.img --since 2026-12-27T00:00`
2. Read files directly from the image: `debugfs -c -R "cat /var/www/.bash_history" web01-copy.img` and
   `debugfs -c -R "stat /var/www/html/uploads/img_2291.php" web01-copy.img`.
3. Metadata interpretation: `mtime` survived the acquisition; `crtime` and `ctime` show when the image/tree was made,
   not when the attacker acted. Which timestamps can you trust, and why must the report say so?
4. Optional: compare with The Sleuth Kit (`fls -r -m / web01-copy.img > body.txt; mactime -b body.txt -d`).

**Task 4 — Super timeline (4.8.a–f)**

1. `python3 scripts/super_timeline.py ./evidence`
2. Map each line to its data source and log type: application log (nginx), OS security log (auth.log), firewall log,
   IDS alert, endpoint/volatile data, file metadata, vulnerability scan (`vuln-scan.csv` — the flaw was known since
   2026-11-30). What would a packet capture or NetFlow from FW01 add (volume exfiltrated)?

**Task 5 — Scope and hunt (4.6.d, 4.7.g)**

1. Run the hunt in `velociraptor-hunt.yaml` against all DMZ Linux hosts (approval required).
2. Hunt in the SIEM for 198.51.100.66 and 203.0.113.200 across all zones for the last 60 days, and for DMZ → SERVERS
   connections on 3306. Check DB01's MariaDB logs for the `shop` account from 10.0.150.20.
3. Decide whether the `deploy` login from the jump host at 15:12:40 is malicious (verify with the change calendar and
   the person — do not assume).

**Task 6 — Decisions: legal hold, notification, reporting (4.7.h, 4.7.a)**

1. The `customers` table was exported and uploaded: treat it as a probable personal-data breach. Record who decides on
   regulator and customer notification and the deadline your jurisdiction sets (ask legal; do not guess).
2. Place the evidence, related mailboxes and tickets under **legal hold**; describe how **e-discovery** requests would
   be served from preserved copies.

**Task 7 — Eradication, recovery and hardening (4.1.d, 4.7.a)**

1. Rebuild WEB01 from the secure baseline (lab 04-01) and redeploy the application through the secure pipeline
   (lab 04-15) with the upload flaw fixed and the WAF virtual patch (lab 04-08).
2. Rotate the database credentials, block DMZ → 3306 (lab 04-13 matrix), allow-list DMZ egress, add alerts for PHP
   files in upload directories and for new cron entries (FIM).

**Task 8 — Report, root cause, lessons learned and disposal (4.7.f, 4.7.e, 4.2.f)**

1. Complete `incident-report-template.txt` (keep it to two pages plus appendices).
2. Root cause: unrestricted file upload known for four weeks (vulnerability management failure) + flat DMZ → database
   access + unrestricted DMZ egress. Write 5 corrective actions with owners and due dates.
3. Disposal plan: retention period agreed with legal; at the end, sanitise or destroy evidence media (clear, purge or
   destroy according to media type) and record a certificate of destruction in the custody log.

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Evidence manifest and custody entry exist; working copy hash equals original | `evidence.manifest`, `sha256sum` |
| 2 | Image analysed only with read-only tools; timestamp caveats written down | Commands used, notes |
| 3 | Timeline answers: initial access 14:02:55 (upload), web shell 14:03, persistence 14:21, beacon 14:22, DB access 15:01:31, exfiltration 15:03 | `super_timeline.py` |
| 4 | Hunt executed with approval; other hosts listed or "none found"; jump-host login verified | Hunt results, notes |
| 5 | Legal hold and notification decision recorded with owner and deadline | Decision log |
| 6 | Report complete with root cause and ≥ 5 corrective actions | Report |
| 7 | Disposal plan with method and certificate | Custody log entry |

## 10. Expected Output

Real output while writing the lab:

```text
$ python3 scripts/make_evidence.py ./evidence
evidence written to ./evidence: web01.img (8388608 bytes) + 5 logs/captures

$ python3 scripts/fs_timeline.py ./evidence/web01.img --since 2026-12-27T00:00
mtime (UTC)          crtime (in image)     size  path
2026-12-27 10:12:00  2026-12-27 18:00:00     20  /var/www/html/uploads/invoice-4471.pdf
2026-12-27 14:03:00  2026-12-27 18:00:00     84  /var/www/html/uploads/img_2291.php
2026-12-27 14:19:00  2026-12-27 18:00:00     37  /tmp/.x/kworker-lab
2026-12-27 14:21:00  2026-12-27 18:00:00    101  /etc/cron.d/php-sess-clean
2026-12-27 15:02:00  2026-12-27 18:00:00     60  /tmp/.x/db.tar.gz.part
2026-12-27 15:02:00  2026-12-27 18:00:00    661  /var/log/nginx/access.log
2026-12-27 15:09:00  2026-12-27 18:00:00    290  /var/www/.bash_history
2026-12-27 15:13:00  2026-12-27 18:00:00    211  /var/log/auth.log

$ python3 scripts/super_timeline.py ./evidence
12-27 10:12:00  file-mtime /var/www/html/uploads/invoice-4471.pdf
12-27 13:58:00  process    pid 977 www-data: php-fpm: pool www
12-27 14:01:12  web        198.51.100.66 GET /upload.php HTTP/1.1 -> 200
12-27 14:02:55  ids        LAB PHP file upload to web root 198.51.100.66 -> 10.0.150.20
12-27 14:02:55  web        198.51.100.66 POST /upload.php HTTP/1.1 -> 200
12-27 14:03:00  file-mtime /var/www/html/uploads/img_2291.php
12-27 14:03:40  web        198.51.100.66 GET /uploads/img_2291.php?c=id HTTP/1.1 -> 200
12-27 14:10:02  web        198.51.100.66 GET /uploads/img_2291.php?c=cat%20config.php HTTP/1.1 -> 200
12-27 14:19:00  file-mtime /tmp/.x/kworker-lab
12-27 14:21:00  file-mtime /etc/cron.d/php-sess-clean
12-27 14:21:58  firewall   fw01 kernel: FWD-ALLOW IN=ens4.150 OUT=wan SRC=10.0.150.20 DST=203.0.113.200 PROTO=TCP DPT=80
12-27 14:22:05  process    pid 3320 www-data: /tmp/.x/kworker-lab --beacon 203.0.113.200
12-27 14:25:11  auth       web01 sudo: www-data : user NOT in sudoers ; TTY=unknown ; PWD=/tmp ; USER=root ; COMMAND=/bin/bash
12-27 14:30:00  web        10.0.10.50 GET /index.php HTTP/1.1 -> 200
12-27 15:01:30  web        198.51.100.66 GET /uploads/img_2291.php?c=mysqldump HTTP/1.1 -> 200
12-27 15:01:31  firewall   fw01 kernel: FWD-ALLOW IN=ens4.150 OUT=ens4.110 SRC=10.0.150.20 DST=10.0.110.60 PROTO=TCP DPT=3306
12-27 15:01:31  process    pid 3415 www-data: sh -c mysqldump -h 10.0.110.60 ...
12-27 15:02:00  file-mtime /tmp/.x/db.tar.gz.part
12-27 15:02:00  file-mtime /var/log/nginx/access.log
12-27 15:03:09  firewall   fw01 kernel: FWD-ALLOW IN=ens4.150 OUT=wan SRC=10.0.150.20 DST=203.0.113.200 PROTO=TCP DPT=80
12-27 15:03:10  ids        LAB large HTTP PUT outbound from DMZ 10.0.150.20 -> 203.0.113.200
12-27 15:09:00  file-mtime /var/www/.bash_history
12-27 15:12:40  auth       web01 sshd[3101]: Accepted publickey for deploy from 10.0.99.5 port 51022 ssh2
12-27 15:13:00  file-mtime /var/log/auth.log

$ debugfs -c -R "stat /var/www/html/uploads/img_2291.php" web01.img | grep time
 ctime: 0x6b347346:00000000 -- Wed Dec 30 02:58:14 2026
 atime: 0x6b311a94:00000000 -- Sun Dec 27 14:03:00 2026
 mtime: 0x6b311a94:00000000 -- Sun Dec 27 14:03:00 2026
crtime: 0x6b315220:00000000 -- Sun Dec 27 18:00:00 2026
```

`ctime` is the moment *you* built the evidence tree, so it and the image SHA-256 differ on every build. Record your own
values in the custody log. The other values above are the same on every build.

## 11. Troubleshooting Scenarios

| # | Investigation pitfall | Consequence |
|---|---|---|
| T1 | Mounting the original image read-write "just to look" | Journal replay and access times change the evidence; hashes no longer match |
| T2 | Trusting `ctime`/`crtime` in the image as attacker activity | Wrong timeline (everything seems to happen at acquisition time) |
| T3 | Mixing local time and UTC between debugfs output and logs | Exfiltration appears before the web shell |
| T4 | Treating the 15:12 `deploy` SSH login as attacker activity without checking | False accusation; real scope question left open |
| T5 | Restoring WEB01 from last week's backup without fixing upload.php | Re-compromise through the same flaw |
| T6 | Deleting the evidence when the ticket closes | Breach of legal hold; evidence unavailable for litigation |

<details><summary>Answer key</summary>

| # | Correct practice | Lesson |
|---|---|---|
| T1 | Open images read-only (`debugfs -c`, `mount -o ro,noload`, write blockers for disks); work on a verified copy | Integrity first |
| T2 | Use `mtime` (and log evidence) for attacker activity; document which timestamps are acquisition artefacts | Metadata needs interpretation |
| T3 | Normalise everything to UTC (`TZ=UTC`) | One clock for one timeline |
| T4 | Verify against the change calendar and the account owner | Evidence, not assumptions |
| T5 | Rebuild from baseline, fix the root cause, then restore data | Recovery without eradication repeats the incident |
| T6 | Retention and disposal decided with legal; certificate of destruction at the end | Disposal is a controlled process |

</details>

## 12. Final Solution

The attacker uploaded a PHP web shell through the unrestricted upload form at 14:02:55 (a flaw known since 30 November),
read the database configuration, installed an inert-marked implant with cron persistence that beaconed to 203.0.113.200,
failed to escalate with sudo, dumped the `customers` table from DB01 over the permitted DMZ → 3306 path at 15:01 and
uploaded it at 15:03, then cleared the shell history. The 15:12 SSH login was a verified, scheduled deployment. WEB01 was
rebuilt from baseline with the fixed application, database credentials rotated, DMZ → database and DMZ egress closed, and
FIM/upload alerts added. Legal decided on notification; evidence is on legal hold with a documented disposal date.

## 13. Lessons Learned

- A known, unpatched critical finding is often the root cause; vulnerability SLAs matter.
- Segmentation and egress control decide whether a web-server compromise becomes a data breach.
- Read-only analysis, hashes and UTC timelines make findings defensible.
- Every data source has blind spots; combine them and state your confidence.
- The incident ends with corrective actions and controlled evidence disposal, not with the rebuild.

## 14. Cleanup and Reset

1. Delete `./evidence`, `web01-copy.img`, `evidence.manifest` and `custody-log.csv` (synthetic data only) —
   in a real case, follow the retention and disposal plan instead.
2. Velociraptor: delete the lab hunt and its results.
3. Revert WEB01, DB01 and FW01 to their clean checkpoints.
