# Lab 05-08 — Baseline Deviation Hunt: Network and Server Profiles Expose an EHR Data Theft

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-05-08-baseline-deviation-and-data-exposure-hunt` |
| Track / Module | Security — CCNA Cybersecurity — [05 Security Policies and Procedures](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | Any OS with Python 3 (no VMs needed); optional Zeek/Security Onion |
| Requirements | Python 3 (standard library); optional Zeek or Security Onion — all free |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 5.7.a–d, 5.8.a–e, 5.9.a–d |
| Validation status | Static review — every script in this lab was run on the bundled synthetic data (section 10) |

## 1. Objective

- Detect deviations from a network baseline in all four profiling elements and explain each one.
- Compare a server profile with its baseline and recognise persistence, privilege and tooling changes.
- Triage deviations: separate true positives from benign changes that the one-day baseline did not contain.
- Scope a data exposure by classifying the staged files into PHI, PSI/PCI, PII and intellectual property.
- Tune detectors: remove two false positives and fix two false negatives, and record the tuning.

## 2. Scenario

Harbor Health Partners (fictional) built its baselines in lab 05-02. A week later the night-shift
analyst sees "something big" on the dashboard at 23:00 on 2026-12-21. You have the day's conn.log
([`data/conn-day2.log`](data/conn-day2.log)), a fresh profile of `ehr-db01` collected next morning
([`data/server-day2-ehr-db01.txt`](data/server-day2-ehr-db01.txt)) and samples of the files found in
`/var/tmp/.cache` on the server ([`data/staged/`](data/staged/listing.txt)). Decide what happened, what
data was exposed and which deviations were not malicious at all.

## 3. Required Devices

| Device | Role | Suggested image | Licence | Qty |
|---|---|---|---|---|
| SOC01 | Analyst workstation | Any OS with Python 3.10+ | Free | 1 |

## 4. Topology

No lab network is built. The clinic network in the data:

```mermaid
flowchart LR
    WS57["ws-0157 172.20.10.57<br/>(compromised)"] -->|"6 h TLS session"| T["198.51.100.77"]
    WS57 -->|"22, 5432, 8443"| DB["ehr-db01 172.20.30.15<br/>critical zone"]
    APP["ehr-app01 172.20.20.40"] -->|5432| DB
    DB -->|"53/udp to external DNS"| D["203.0.113.53"]
    DB -->|"2.4 GB TLS 23:05"| X["203.0.113.99"]
    BK["backup01 172.20.20.60"] -->|"22 at 01:00"| DB
    JUMP["jump 172.20.99.5"] -->|22| DB
```

## 5. IP Addressing Table

| Host | Address | Baseline role |
|---|---|---|
| ehr-db01 | 172.20.30.15 | Critical database (clients: ehr-app01 5432, backup01 22) |
| ehr-app01 | 172.20.20.40 | Only database client |
| backup01 | 172.20.20.60 | Nightly backup at 01:00 |
| jump host | 172.20.99.5 | Administrator access |
| ws-0157 | 172.20.10.57 | Ordinary workstation |
| 198.51.100.77, 203.0.113.53, 203.0.113.99 | RFC 5737 | Never seen in the baseline |

## 6. VLAN Table

Not applicable — no network is built.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/baseline.json](data/baseline.json) | Network baseline saved in lab 05-02 (copy) |
| [data/conn-day2.log](data/conn-day2.log) | Day under investigation (`gen_conn_log.py --date 2026-12-21 --seed 21 --inject`) |
| [data/server-baseline-ehr-db01.txt](data/server-baseline-ehr-db01.txt), [data/server-day2-ehr-db01.txt](data/server-day2-ehr-db01.txt) | Server profiles before and after |
| [data/staged/](data/staged/listing.txt) | Listing and synthetic samples of the staged files |
| [scripts/deviation.py](scripts/deviation.py) | Network deviation finder (imports `profile_conn.py`) |
| [scripts/server_diff.py](scripts/server_diff.py) | Section-aware server profile diff with flags |
| [scripts/data_discovery.py](scripts/data_discovery.py) | Protected-data scanner from lab 05-03 (copy) |
| [scripts/gen_conn_log.py](scripts/gen_conn_log.py) | Generator with `--inject` (reproduces the day) |

## 8. Implementation Steps

**Task 1 — Network deviations (5.7.a–d).**

```bash
python3 scripts/deviation.py data/baseline.json data/conn-day2.log --critical 172.20.30.0/24
```

For each block write *what* deviates and *why it matters*: the 23:00 throughput spike is one 2.4 GB TLS upload
from the database (databases do not browse the Internet); the 6-hour TLS session from 172.20.10.57 is far beyond
the 27-second p95 (tunnel or interactive C2); port 8443 is new; the critical zone has five new paths.

**Task 2 — Triage the false positives.** Reproduce a clean day and compare:

```bash
python3 scripts/gen_conn_log.py --date 2026-12-21 --seed 21 > /tmp/clean.log
python3 scripts/deviation.py data/baseline.json /tmp/clean.log
```

The clean day still reports `MORE CLIENTS on 445/tcp` and `NEW path 172.20.99.5 -> 172.20.30.15:22`. Both are
benign (another workstation used the file share; an administrator used the jump host as allowed). Record them as
*baseline gaps*: a one-day baseline is too small — extend it to several weeks and express the critical matrix as
*allowed sources and ports*, not exact host pairs.

**Task 3 — Server deviations (5.8.a–e).**

```bash
python3 scripts/server_diff.py data/server-baseline-ehr-db01.txt data/server-day2-ehr-db01.txt
```

Map each change to a profiling element: listening port 8443 owned by `kworkerd` (5.8.a — a name that imitates a
kernel thread, but kernel threads never own sockets); `svc_backup` with uid 0 logged in from 172.20.10.57 (5.8.b —
a backdoor root account); `postgres kworkerd`, `root rclone` (5.8.c); a new cron job every 10 minutes from
`/var/tmp/.cache` (5.8.d — persistence and beaconing); `rclone` installed (5.8.e — a legitimate sync tool used
for exfiltration).

**Task 4 — Join network and server evidence.** Build one timeline (UTC): 09:02 tunnel starts from ws-0157;
15:00 SSH/PostgreSQL attempts from ws-0157 to ehr-db01; 15:12 `kworkerd` written to `/var/tmp/.cache` (listing); 15:15 connection to its 8443 listener; 22:00–22:29 external DNS; 22:58 `ehr_full.tar` written; 23:05 2.4 GB upload to 203.0.113.99
(`rclone.conf` points there). State the two hosts to isolate and the account to remove.

**Task 5 — Scope the data exposure (5.9.a–d).**

```bash
python3 scripts/data_discovery.py data/staged
```

Read the labels, then correct the two **false negatives** by hand and in code:

1. `pgpass-redacted.txt` is labelled Internal, yet a `.pgpass` line (`host:port:db:user:password`) is a credential
   → PSI. Add a detector for the five-field `.pgpass` pattern and for `rclone.conf` access keys.
2. `staff_contacts.csv` is labelled Public, yet home addresses and personal mobile numbers of staff are PII.
   Add a rule: a CSV header containing `home_address` raises the file to Confidential.

Also discuss: `billing_cards.csv` links card data to MRNs — payment information about health care that identifies
a patient is PHI under HIPAA as well as cardholder data under PCI DSS.

**Task 6 — Report.** Write the scoping statement: affected systems, accounts, time window, data categories and
record counts (from `tar -tvf` in a real case), and which notification assessments are needed (privacy officer:
PHI; acquirer: card data; legal: trade secret; HR: staff PII).

### Success criteria (measurable)

| # | Criterion |
|---|---|
| 1 | All five malicious network deviations and both benign ones correctly classified |
| 2 | All nine server-profile changes mapped to an element 5.8.a–e |
| 3 | Joint timeline with at least six UTC entries from network, server and file evidence |
| 4 | After tuning, `data_discovery.py` labels `pgpass-redacted.txt` Restricted and `staff_contacts.csv` Confidential |
| 5 | Exposure statement names PHI, PSI/PCI, PII and IP with the responsible stakeholder for each |

## 9. Verification

| Check | Evidence | Proves |
|---|---|---|
| Throughput | 23:00 spike traced to one flow | 5.7.a |
| Duration | Three over-long TLS sessions explained | 5.7.b |
| Ports | New 8443, more PostgreSQL clients | 5.7.c |
| Critical space | Five new paths, one benign | 5.7.d |
| Server profile | Nine changes mapped | 5.8.a–e |
| Protected data | Corrected labels and exposure statement | 5.9.a–d |

## 10. Expected Output

Actual output of `deviation.py` on the day under investigation:

```text
== Throughput deviations ==
  23:00 UTC 5.362 Mbit/s vs baseline 0.005
      172.20.30.15 -> 203.0.113.99:443 2.40 GB
      172.20.10.51 -> 172.20.20.30:445 0.01 GB
== Session duration deviations (> 3 x baseline p95) ==
  172.20.10.57 -> 198.51.100.77:443 ssl 6.11 h (baseline p95 26.85 s)
  172.20.10.57 -> 172.20.30.15:8443 ssl 0.53 h (baseline p95 26.85 s)
  172.20.30.15 -> 203.0.113.99:443 ssl 0.82 h (baseline p95 26.85 s)
== Ports used deviations ==
  MORE CLIENTS on 53/udp: 20 -> 21
  MORE CLIENTS on 443/tcp: 29 -> 31
  MORE CLIENTS on 5432/tcp: 1 -> 2
  MORE CLIENTS on 445/tcp: 19 -> 20
  MORE CLIENTS on 22/tcp: 2 -> 3
  NEW port 8443/tcp (ssl) flows=1 clients=1
== Critical asset address space deviations ==
  NEW path 172.20.10.57 -> 172.20.30.15:22/tcp flows=7 bytes=16800
  NEW path 172.20.10.57 -> 172.20.30.15:5432/tcp flows=7 bytes=16800
  NEW path 172.20.10.57 -> 172.20.30.15:8443/tcp flows=1 bytes=4320000
  NEW path 172.20.30.15 -> 203.0.113.53:53/udp flows=30 bytes=7500
  NEW path 172.20.30.15 -> 203.0.113.99:443/tcp flows=1 bytes=2400600000
  NEW path 172.20.99.5 -> 172.20.30.15:22/tcp flows=2 bytes=2793706
```

Actual output on the clean day (Task 2):

```text
== Throughput deviations ==
== Session duration deviations (> 3 x baseline p95) ==
== Ports used deviations ==
  MORE CLIENTS on 445/tcp: 19 -> 20
== Critical asset address space deviations ==
  NEW path 172.20.99.5 -> 172.20.30.15:22/tcp flows=2 bytes=2793706
```

Actual output of `server_diff.py`:

```text
### listening-ports (proto local-address:port process)
  + tcp 0.0.0.0:8443 users:(("kworkerd"))   <-- listens on all addresses
### logged-in-users (user tty from)
  + svc_backup pts/1 (172.20.10.57)
### service-accounts (uid<1000 or nologin shell, with a running process)
  + svc_backup uid=0 shell=/bin/bash   <-- uid 0 = root-equivalent account
### interactive-accounts (login shell)
  + svc_backup uid=0 /bin/bash   <-- uid 0 = root-equivalent account
### running-processes (user command, deduplicated)
  + postgres kworkerd
  + root bash
  + root rclone
### running-tasks: cron
  + postgres: */10 * * * * /var/tmp/.cache/kworkerd --check https://203.0.113.99/ping >/dev/null 2>&1   <-- runs from a temporary/hidden folder; contacts a URL
### applications (dpkg or rpm, name version)
  + rclone 1.68.2-1.el9
9 change(s) against the baseline
```

Actual output of `data_discovery.py data/staged` before tuning:

```text
billing_cards.csv  ->  Restricted
    PSI:payment-card(PCI)              x2  e.g. ************1111, ************4444
listing.txt  ->  Internal
patients_export.csv  ->  Restricted
    PHI:diagnosis-linked-to-patient    x3  e.g. E11.9, J45.30, N18.30
    PHI:medical-record-number          x3  e.g. *******0023, *******0057, *******0102
pgpass-redacted.txt  ->  Internal
staff_contacts.csv  ->  Public
    PII:email                          x2  e.g. m.***@corp.example.com, t.***@corp.example.com
    PII:phone                          x2  e.g. 555-0181, 555-0182
trial-protocol-HH-ONC-2.txt  ->  Confidential
    IP:marking-or-keyword              x3  e.g. confidential, proprietary, trade secret
share classification (highest label found): Restricted
```

## 11. Troubleshooting Scenarios

| # | Injected problem | Symptom | Root cause | Fix |
|---|---|---|---|---|
| A | False positive: jump-host SSH to ehr-db01 | `NEW path 172.20.99.5 -> ...:22` on a clean day | Baseline built from one day, exact host pairs | Longer baseline; allow-list by role (admin subnet → 22) |
| B | False positive: one more SMB client | `MORE CLIENTS on 445/tcp` | Client counts vary daily | Alert on client *type* changes (a server or the critical zone as client), not on +1 |
| C | False negative: `.pgpass` credential | Labelled Internal | No detector for credential file formats | Add `.pgpass`/`rclone.conf` detectors → PSI |
| D | False negative: staff home addresses | Labelled Public | Address detection missing; e-mail/phone treated as business contact | Header-based PII rule for `home_address`, personal mobile |
| E | `ModuleNotFoundError: profile_conn` | `deviation.py` fails | Script copied without `profile_conn.py` | Keep both files in the same folder |

## 12. Final Solution

ws-0157 was compromised and used a 6-hour TLS tunnel; from it the attacker reached ehr-db01, created a root-equivalent
account `svc_backup`, planted `kworkerd` (listener on 8443 and a 10-minute cron beacon), installed `rclone`, staged
`ehr_full.tar` and uploaded 2.4 GB to 203.0.113.99 at 23:05. Exposed data: PHI (patient export), PSI/PCI (card data
linked to MRNs, database and cloud credentials), staff PII and a confidential trial protocol (IP). Isolate ws-0157 and
ehr-db01, remove `svc_backup`, rotate the `ehr_reader` credential and any rclone keys, block the three external
addresses, preserve evidence (lab 05-05) and start the notification assessments.

## 13. Lessons Learned

- Every profile element found part of the attack; none found all of it. Correlation across network, server and data is the skill.
- A baseline must be long enough and abstract enough (roles, not single hosts), or it produces noise that hides the signal.
- Masquerading names (`kworkerd`) fail against profiles that record *who owns the socket* and *where the binary lives*.
- Legitimate tools (rclone) in an unexpected place are as suspicious as malware.
- Data classification decides the business impact; tune detectors on real formats (credential files, addresses) before you need them.

## 14. Cleanup and Reset

Delete `/tmp/clean.log` and any tuned copies of the scripts you do not want to keep; `git checkout -- scripts/ data/`
restores the originals. No VMs or network objects were created.
