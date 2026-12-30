# Lab 03-05 — Backups, Storage and Recovery Metrics: Full, Incremental, Differential, Immutable, Restore-Tested

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-03-05-backups-recovery-metrics` |
| Track / Module | Security — CompTIA Security+ — [03 Security Architecture](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | Any Linux VM (VirtualBox, Hyper-V, VMware Workstation) or a physical Linux host |
| Requirements | Ubuntu 24.04 (free) with Python 3.12+ and PyYAML, age, OpenSSL, e2fsprogs (`chattr`), mdadm (optional RAID task) |
| Exam mapping | CompTIA Security+ SY0-801 — 3.4 (3.4.d, 3.4.e, 3.4.g, 3.4.j) |
| Validation status | `backup_lab.py`, `demo_week.sh`, `recovery_metrics.py` and the `chattr` immutability step were executed on Ubuntu 24.04 (Python 3.13, age 1.1) while writing the lab; outputs in section 10 are real (byte counts vary with random data). The optional RAID task is static review |

## 1. Objective

- Compare **backup** types (full, incremental, differential, snapshot) and define **scope** (what is in and out),
  **retention** and **immutability**; prove recoverability by **restoration testing** (3.4.e).
- Explain **storage** resilience: RAID levels, snapshots, replication, NAS/SAN, object storage with object lock,
  on-site vs off-site vs offline copies (3.4.d).
- Relate backups to **disaster recovery**: the restore chain, an encrypted off-site copy, and a ransomware event
  (3.4.g).
- Calculate **recovery metrics**: **RTO**, **RPO**, **MTTR** and **MTBF**, and availability from real incident data
  (3.4.j).

## 2. Scenario

Corp Example's file server FS01 is backed up "somehow". After a ransomware scare the IT manager asks you to
implement a documented backup scheme (Monday full, daily incremental or differential, encrypted, immutable
copies), prove that restores work, and report last year's recovery performance against the targets agreed in the
business impact analysis.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| FS01 | Ubuntu Server 24.04 VM, 2 GB, optional 3 extra 1 GB virtual disks | File server, backup repository, metrics | Yes |

## 4. Topology

```mermaid
flowchart LR
    SRC["FS01 /srv/share<br/>(source)"] -- "Mon full, Tue-Thu incr/diff<br/>age-encrypted" --> REPO["Backup repository<br/>(separate disk, chattr +i)"]
    REPO -- "copy" --> OFF["Off-site / offline copy<br/>(3-2-1-1-0)"]
    REPO -- "restore chain + hash verify" --> TEST["Restore test area"]
    INC["incidents.csv + targets.yaml"] --> MET["recovery_metrics.py<br/>RTO, RPO, MTTR, MTBF"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| FS01 | eth0 | 10.0.100.30/24 | File server (the lab needs no network) |

## 6. VLAN Table

Not applicable — single host.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/backup_lab.py](scripts/backup_lab.py) | Full/incremental/differential backup with hash manifest, optional age encryption, restore chain, verify |
| [scripts/demo_week.sh](scripts/demo_week.sh) | Simulates Mon–Thu changes and backups (`KIND=incr` or `KIND=diff`) |
| [scripts/recovery_metrics.py](scripts/recovery_metrics.py) | RTO/RPO compliance per incident; MTTR, MTBF, availability per system |
| [data/incidents.csv](data/incidents.csv), [data/targets.yaml](data/targets.yaml) | One year of synthetic incidents and BIA targets |

## 8. Implementation Steps

**Task 1 — Define the scheme before you run anything.** Write down: **scope** (all of `/srv/share`, excluding
temp and cache folders; system state backed up separately), **frequency** (full Monday, daily incremental or
differential), **retention** (for example 4 weekly fulls, 12 monthly, 7 yearly for finance — driven by retention
requirements from lab 03-04), **copies** (3-2-1-1-0: three copies, two media, one off-site, one offline or
immutable, zero errors in restore tests), **encryption** (backup key held by two custodians).

**Task 2 — Incremental vs differential.** Copy this lab folder to `~/lab` and work from there.

```bash
pip install pyyaml; sudo apt-get install -y age
cd ~/lab
bash scripts/demo_week.sh ~/bk                 # KIND=incr is the default
KIND=diff bash scripts/demo_week.sh ~/bk
```

Compare: incrementals stay small but a restore needs the full plus **every** incremental; differentials grow
daily but a restore needs only the full plus the **newest** differential.

**Task 3 — Ransomware and restore test.** Simulate encryption of the live data (only inside `~/bk/src`), then
restore and verify against the hash manifest:

```bash
cd ~/bk
for f in src/finance/*.dat; do openssl enc -aes-256-cbc -pbkdf2 -pass pass:ransom -in "$f" -out "$f.locked" && rm "$f"; done
python3 ~/lab/scripts/backup_lab.py restore repo-incr 004-incr restore-incr --identity keys/backup.key
python3 ~/lab/scripts/backup_lab.py restore repo-diff 004-diff restore-diff --identity keys/backup.key
python3 ~/lab/scripts/backup_lab.py verify restore-diff repo-diff 004-diff
```

Time the restores: that measured time is the input for your RTO, not the time the backup took. A backup that was
never restored is a hope, not a control.

**Task 4 — Immutability.** An attacker with admin rights on FS01 deletes backups first. Make the repository
immutable and try:

```bash
sudo chattr +i repo-incr/*.age repo-incr/catalog.json
rm -f repo-incr/001-full.tar.gz.age            # Operation not permitted
sudo chattr -i repo-incr/catalog.json          # the catalog must stay writable for the next backup
```

`chattr +i` can be undone by root on the same host, so it only teaches the idea; real immutability lives outside
the protected host's admin domain: object storage with object lock (compliance mode), WORM media, hardened
repositories with separate credentials, offline tape.

**Task 5 — Storage resilience (optional, three extra disks).** Build RAID 5 and fail a disk:

```bash
sudo mdadm --create /dev/md0 --level=5 --raid-devices=3 /dev/sdb /dev/sdc /dev/sdd
sudo mdadm /dev/md0 --fail /dev/sdc && cat /proc/mdstat     # degraded [U_U], data still readable
```

RAID protects against a disk failure, not against deletion, corruption or ransomware — those replicate to every
disk instantly. That is why RAID, snapshots and replication complement backups but never replace them.

**Task 6 — Recovery metrics.**

```bash
python3 scripts/recovery_metrics.py data/incidents.csv data/targets.yaml
```

Explain each miss and its fix: the controller firmware incident (no spare, no tested runbook → RTO miss), the
ransomware incident (offline copy one day old → RPO miss; slow restore → RTO miss). Then explain why a
"99.7 % available" server can still be a business problem: availability hides how long each outage lasted.

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Written backup scheme with scope, frequency, retention, copies and key custody | Notes |
| 2 | Incremental chain (full + 3 incr) and differential chain (full + newest diff) restored | `restore` output |
| 3 | `verify` reports all files matching for a complete restore and flags a missing file | `verify` output |
| 4 | Deleting an immutable backup file fails | `rm` error, `lsattr` |
| 5 | Metrics output reproduced; each RTO/RPO miss has a root cause and an improvement | `recovery_metrics.py` |
| 6 | (Optional) RAID 5 survives one failed disk; you explain why it is not a backup | `/proc/mdstat` |

## 10. Expected Output

Real output (Ubuntu 24.04, Python 3.13, age 1.1):

```text
$ bash scripts/demo_week.sh ~/bk
001-full: 21 file(s), 402380 bytes -> 001-full.tar.gz.age
002-incr: 2 file(s), 20612 bytes -> 002-incr.tar.gz.age
003-incr: 2 file(s), 20616 bytes -> 003-incr.tar.gz.age
004-incr: 2 file(s), 20617 bytes -> 004-incr.tar.gz.age
001-full   full   21 file(s)  402380 B encrypted
002-incr   incr    2 file(s)   20612 B encrypted
003-incr   incr    2 file(s)   20616 B encrypted
004-incr   incr    2 file(s)   20617 B encrypted

$ KIND=diff bash scripts/demo_week.sh ~/bk
001-full: 21 file(s), 402438 bytes -> 001-full.tar.gz.age
002-diff: 2 file(s), 20599 bytes -> 002-diff.tar.gz.age
003-diff: 3 file(s), 40700 bytes -> 003-diff.tar.gz.age
004-diff: 4 file(s), 60804 bytes -> 004-diff.tar.gz.age
001-full   full   21 file(s)  402438 B encrypted
002-diff   diff    2 file(s)   20599 B encrypted
003-diff   diff    3 file(s)   40700 B encrypted
004-diff   diff    4 file(s)   60804 B encrypted

$ for f in src/finance/*.dat; do openssl enc -aes-256-cbc -pbkdf2 -pass pass:ransom -in "$f" -out "$f.locked" && rm "$f"; done
$ ls src/finance | head -3
ledger-1.dat.locked
ledger-10.dat.locked
ledger-11.dat.locked
$ python3 ~/lab/scripts/backup_lab.py restore repo-incr 004-incr restore-incr
001-full is encrypted: --identity required
$ python3 ~/lab/scripts/backup_lab.py restore repo-incr 004-incr restore-incr --identity keys/backup.key
restored 004-incr using chain 001-full + 002-incr + 003-incr + 004-incr in 0.02s
$ python3 ~/lab/scripts/backup_lab.py restore repo-diff 004-diff restore-diff --identity keys/backup.key
restored 004-diff using chain 001-full + 004-diff in 0.02s
$ python3 ~/lab/scripts/backup_lab.py verify restore-diff repo-diff 004-diff
verify 004-diff: 24/24 files match
$ rm restore-incr/finance/ledger-Wed.dat   # simulate a lost increment / partial restore
$ python3 ~/lab/scripts/backup_lab.py verify restore-incr repo-incr 004-incr
MISSING  finance/ledger-Wed.dat
verify 004-incr: 23/24 files match

$ sudo chattr +i repo-incr/*.age repo-incr/catalog.json
$ rm -f repo-incr/001-full.tar.gz.age
rm: cannot remove 'repo-incr/001-full.tar.gz.age': Operation not permitted
$ lsattr repo-incr/001-full.tar.gz.age
----i---------e------- repo-incr/001-full.tar.gz.age

$ python3 scripts/recovery_metrics.py data/incidents.csv data/targets.yaml
system failed at         down h   RTO loss h   RPO  cause
fs01   2026-01-14T08:10    3.50     4   7.17    24  disk failure (RAID rebuild)
fs01   2026-03-02T13:05    1.25     4  12.08    24  accidental deletion of finance folder
fs01   2026-05-19T22:30    7.50     4  21.50    24  controller firmware bug RTO-MISS
fs01   2026-08-07T09:00   10.50     4  32.00    24  ransomware on mapped drive (restore from offline copy) RTO-MISS RPO-MISS
fs01   2026-11-23T15:45    0.75     4   2.75    24  power supply failure (single PSU)
erp01  2026-02-10T10:00    0.33     1   0.08  0.25  cluster failover after node crash
erp01  2026-09-01T03:00    0.75     1   0.03  0.25  database corruption (log shipping replay)

system fails  MTTR h   MTBF h  avail %  target
fs01       5    4.70   1747.3   99.732    99.5
erp01      2    0.54   4379.5   99.988    99.9

2 incident(s) missed RTO or RPO
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause and fix |
|---|---|---|---|---|
| T1 | Delete `002-incr.tar.gz.age` and restore `004-incr` | `FileNotFoundError`; or, if skipped, files from Tuesday missing | `verify` | A broken incremental chain loses every later increment; protect the whole chain, run periodic synthetic fulls |
| T2 | Lose `keys/backup.key` | `restore` cannot decrypt | `age -d` error | Encrypted backups need key escrow (two custodians, sealed copy off-site) |
| T3 | Run an `incr` backup while `catalog.json` is immutable | `PermissionError` writing the catalog | `lsattr` | Immutability must be designed into the workflow (append-only repository, object lock per object) |
| T4 | Delete a file from `src` after the full, then restore the latest incremental | The deleted file comes back | Compare with the source | This teaching tool does not record deletions; real tools track them per snapshot |
| T5 | Put the backup repository on the same disk and the same admin account as FS01 | Ransomware encrypts backups too | Architecture review | Separate media, credentials and location; offline/immutable copy |

## 12. Final Solution

FS01 backups: Monday full plus daily incrementals (smaller) or differentials (faster restore), encrypted to a key
held by two custodians, written to a separate repository with an immutable and an off-site copy, and a monthly
restore test that verifies hashes and records restore time. Recovery metrics show fs01 misses its 4 h RTO twice;
improvements: hardware spares and a tested runbook (firmware), more frequent immutable snapshots and a faster restore
path (ransomware).

## 13. Lessons Learned

- RTO is measured by restore tests; RPO is set by backup frequency and replication lag.
- MTTR and MTBF describe repair speed and reliability; availability alone hides long outages.
- RAID, snapshots and replication are availability tools; only isolated, immutable, tested backups recover from
  deletion and ransomware.
- Encrypted backups need key management as much as the data needs backups.

## 14. Cleanup and Reset

```bash
sudo chattr -R -i ~/bk 2>/dev/null; rm -rf ~/bk
sudo mdadm --stop /dev/md0 && sudo mdadm --zero-superblock /dev/sdb /dev/sdc /dev/sdd   # optional RAID task
```
