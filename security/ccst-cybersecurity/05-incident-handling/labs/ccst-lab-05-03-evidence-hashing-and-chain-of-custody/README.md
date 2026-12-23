# Lab 05-03 — Evidence Collection, Disk Imaging, Hashing and Chain of Custody

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-05-03-evidence-hashing-and-chain-of-custody` |
| Track / Module | Security — CCST Cybersecurity — [05 Incident Handling](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 180 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V |
| Requirements | Ubuntu 24.04 forensic VM (dc3dd, Python 3), Windows 11 Enterprise evaluation, all free; not CML-Free compatible |
| Exam mapping | CCST Cybersecurity 100-160 — 5.2 |
| Validation status | Static review — `coc_log.py` was run here on scratch files (add, verify, tamper detection); collection and imaging scripts not executed |

> **Authorisation:** collect evidence only from systems you are authorised to examine. Here the
> sources are your own lab VMs and a disk image the setup script creates.

## 1. Objective

- Name the sources of evidence (artefacts) on Windows and Linux endpoints and rank them by order of volatility (RFC 3227).
- Collect volatile data and event logs without changing the source more than necessary, documenting tool, time and operator.
- Create a forensic image of removable media with `dc3dd`, hash it with SHA-256 and examine a copy read-only.
- Keep a chain of custody on paper and in a hash-chained digital log; prove that a modified file or a modified log entry is detected.

## 2. Scenario

HR suspects a receptionist copied patient data to a USB stick and to "a personal cloud". The
stick (item E03) has been handed to IT; the receptionist's PC (CL01) is still running. Legal
wants evidence that could be used in a disciplinary hearing: everything must be collected in the
right order, hashed and accounted for.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| FOR01 | Forensic workstation | Ubuntu 24.04 Desktop (`sudo apt install dc3dd dosfstools python3`) | 2 / 4 GB | 1 |
| CL01 | Evidence source | Windows 11 Enterprise evaluation (Sysmon optional) + second virtual disk E: as the "evidence collection drive" | 2 / 4 GB | 1 |
| IR-NET | Isolated segment | Internal network / private switch | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    CL01["CL01 suspect PC<br/>10.0.110.21<br/>E: evidence drive"] --- N(("IR-NET<br/>10.0.110.0/24"))
    FOR01["FOR01 forensic WS<br/>10.0.110.50<br/>/cases/2026-001"] --- N
    USB["E03 'USB stick'<br/>usb.raw (64 MiB)"] -.->|"loop, read-only"| FOR01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| CL01 | Ethernet | 10.0.110.21/24 | Evidence source |
| FOR01 | ens3 | 10.0.110.50/24 | Forensic workstation (SSH/SMB to receive files) |

## 6. VLAN Table

Not applicable — one isolated incident-response segment.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Export-LabEvidence.ps1](scripts/Export-LabEvidence.ps1) | CL01 | Volatile data + EVTX exports + SHA-256 manifest |
| [scripts/collect-linux-volatile.sh](scripts/collect-linux-volatile.sh) | any Linux host | Same for Linux (used on FOR01 for practice and in lab 05-06) |
| [scripts/make-evidence-usb.sh](scripts/make-evidence-usb.sh) | FOR01 (instructor/prep) | Builds the 64 MiB "USB stick" image with a deleted file |
| [scripts/coc_log.py](scripts/coc_log.py) | FOR01 | Hash-chained chain-of-custody log |
| [data/chain-of-custody-form.md](data/chain-of-custody-form.md) | — | Paper form |

## 8. Implementation Steps

**Task 1 — Plan the collection (5.2)**

1. List the artefacts you expect on CL01 and E03 and order them by volatility: memory, network connections/ARP/DNS cache, processes and sessions, services/tasks, event logs, files on disk, the USB stick.
2. Decide what you will **not** do and why (no antivirus scan before collection, no browsing the suspect's files on the live system, no shutdown before volatile data is saved). Memory acquisition tools (e.g. WinPmem, DumpIt) exist; in this lab you record their place in the order but do not use them.
3. Open the case: `sudo mkdir -p /cases/2026-001 && sudo chown $USER /cases/2026-001` on FOR01; start the paper form.

**Task 2 — Live collection from CL01 (5.2)**

1. Elevated PowerShell on CL01: `.\Export-LabEvidence.ps1 -OutputPath E:\case-2026-001\CL01`. Note start/end time and that the tool itself runs on the suspect system (it changes some state — document it).
2. Check `00-time.txt`: CL01's clock and time zone vs FOR01's `date -u`. Record the offset; it matters for timelines.
3. Copy the folder to FOR01 (`scp -r` from CL01's OpenSSH client, or an SMB share on FOR01). On FOR01 verify the manifest: re-hash files and compare with `MANIFEST-sha256.csv` (`sha256sum *` and compare; hashes in the CSV are upper-case hex).
4. Record items: `E01` = `Security.evtx`, `E02` = the volatile-data folder as a tarball (`tar -cf CL01-volatile.tar CL01/` then hash).
   ```bash
   cd /cases/2026-001
   python3 ~/lab0503/scripts/coc_log.py add --log coc.jsonl --item E01 --file CL01/Security.evtx --action collected --person "Your Name" --location "FOR01 /cases/2026-001" --reason "Exported from CL01 with wevtutil"
   python3 ~/lab0503/scripts/coc_log.py add --log coc.jsonl --item E02 --file CL01-volatile.tar --action collected --person "Your Name" --location "FOR01 /cases/2026-001" --reason "Volatile data CL01"
   ```

**Task 3 — Image the USB stick (5.2)**

1. Preparation (instructor or you, before "seizure"): `sudo bash scripts/make-evidence-usb.sh /cases/prep/usb.raw`.
2. Attach it **read-only** as a block device and hash the source: `LOOP=$(sudo losetup --find --show --read-only /cases/prep/usb.raw)`; `sudo sha256sum $LOOP`.
3. Image with hashing and a log: `sudo dc3dd if=$LOOP of=/cases/2026-001/E03-usb.img hash=sha256 log=/cases/2026-001/E03-usb.img.log`.
4. Compare: the hash in the dc3dd log, `sha256sum E03-usb.img` and the source hash must be identical. Add `E03` to the custody log; `sudo losetup -d $LOOP`.
5. Work on a **copy**: `cp E03-usb.img /cases/2026-001/work/E03-copy.img`; mount read-only: `sudo mount -o ro,loop,noexec,nodev /cases/2026-001/work/E03-copy.img /mnt/e03`.

**Task 4 — Find artefacts (5.2)**

1. `ls -laR /mnt/e03` — note the hidden `.cache/export.csv` (patient data) and `notes.txt` (intent).
2. Deleted file: `sudo umount /mnt/e03`, then `sudo apt install -y sleuthkit` and `fls -r -d /cases/2026-001/work/E03-copy.img` lists deleted entries (`todo-delete.txt`); `icat` with the inode number recovers it. Record it as an artefact.
3. On CL01's evidence: in `Security.evtx` (open on CL01's Event Viewer *Open Saved Log*, or on FOR01 with `python-evtx` if installed) look for removable-storage and logon events at the time in question; in `03-dnscache.txt` look for cloud-storage domains. Build a 5-line artefact table (artefact, source, what it shows, item ID).

**Task 5 — Transfers and tamper detection (5.2)**

1. Simulate a transfer to the evidence safe: `coc_log.py add --item E03 --file E03-usb.img --action transferred --person "IR Lead" --location "Evidence safe shelf 2" --reason "Storage"` and fill the same line on the paper form.
2. `coc_log.py verify --log coc.jsonl` → `VERIFIED`.
3. Tamper test on a **copy of the case folder**: append one byte to the copied `E03-usb.img` → `HASH MISMATCH`; edit a person's name in the copied `coc.jsonl` → `ENTRY #n MODIFIED`.
4. Write two sentences on what would happen to this evidence in a hearing if the chain had a gap.

## 9. Verification

| Check | Evidence | Proves |
|---|---|---|
| Order of volatility | Ordered artefact list; collection timestamps follow it | Preservation principles (5.2) |
| Integrity | Matching hashes: source loop device, dc3dd log, image file | Preserving digital evidence (5.2) |
| Read-only analysis | Mount options `ro,noexec,nodev`; analysis on copy | Preservation (5.2) |
| Artefacts | Table with hidden export, notes, deleted file, DNS cache, events | Sources of evidence (5.2) |
| Chain of custody | Paper form + `coc_log.py verify` VERIFIED; tamper tests FAILED as expected | Chain of custody (5.2) |

## 10. Expected Output

`coc_log.py` (output produced when the script was run here on scratch files):

```text
#1 E01 collected sha256=bdcf4c994585af6d...
#2 E02 collected sha256=9b75290f6a6359a2...
#3 E01 transferred sha256=bdcf4c994585af6d...
VERIFIED: chain intact and all evidence hashes match
HASH MISMATCH e1.bin (item E01): evidence changed since entry #3
VERIFICATION FAILED
ENTRY #3 MODIFIED after it was written
```

Representative dc3dd summary:

```text
dc3dd completed at 2026-12-20 11:42:07 +0000
67108864 bytes ( 64 M ) copied ( 100% ), 0.3 s, 210 M/s
input results for device `/dev/loop0':
   131072 sectors in
   0 bad sectors replaced by zeros
   8c1f...e4a2 (sha256)
output results for file `/cases/2026-001/E03-usb.img':
   131072 sectors out
```

## 11. Troubleshooting Scenarios

**Fault A — image hash differs from the source hash** — the source was mounted read-write between hashing and imaging (the filesystem updated metadata), or a different device was hashed. Always attach read-only (`losetup --read-only`, hardware write blocker for physical media) and record the device path.

**Fault B — `wevtutil epl` fails for the Sysmon log** — Sysmon is not installed; note "not present" rather than leaving it blank.

**Fault C — `fls` shows nothing deleted** — the image was created from the copy after a tool "cleaned" it, or the deleted entry was overwritten. Re-create `usb.raw` and image again; document what happened.

**Fault D — time stamps in CL01 files are hours off** — CL01 runs in a local time zone and the files mix local and UTC. Note offsets; convert to UTC in the report.

## 12. Final Solution

Case folder `/cases/2026-001` with E01 (Security.evtx), E02 (volatile data), E03 (USB image with
dc3dd log), a working copy analysed read-only, an artefact table including the recovered deleted
file, a paper chain-of-custody form and a `coc.jsonl` log that verifies — and fails as expected
in the tamper tests.

## 13. Lessons Learned

- Collect from most to least volatile; every action on a live system changes it, so document it.
- Hash at collection, after every transfer and before analysis; compare, do not just compute.
- Analyse copies, never the original; mount read-only.
- Deleted does not mean gone — and absence of evidence must also be documented.
- A chain of custody is about people and time, not only hashes.

## 14. Cleanup and Reset

1. FOR01: `sudo umount /mnt/e03 2>/dev/null; sudo losetup -D`; `sudo rm -rf /cases` when the course is over (lab data only).
2. CL01: delete `E:\case-2026-001`.
