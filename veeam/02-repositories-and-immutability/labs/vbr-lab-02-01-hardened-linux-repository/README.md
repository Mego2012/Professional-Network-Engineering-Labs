# Lab 02-01 — Hardened Linux Repository with XFS Reflink, Single-Use Credentials and Immutability

**Scope:** Exam — VMCE+ (VBR v13). Also valid for v12 (legacy VMCE v12).

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-02-01-hardened-linux-repository` |
| Track / Module | Veeam — [02 Repositories and Immutability](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — hardened repository build, immutability proof and attack attempts |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VBR v13 (Community Edition); Ubuntu Server 24.04 LTS (free); VBR01 and HV01 from lab 01-01 |
| Exam mapping | VMCE+ — repositories, hardened repository, immutability, backup methods, retention |
| Validation status | Static review — bash script checked with `bash -n` and ShellCheck, PowerShell not executed |

## 1. Objective

- Prepare an Ubuntu Server 24.04 VM as a hardened repository: XFS with reflink, dedicated non-root user, time sync, host firewall.
- Add it to VBR01 with **single-use credentials**, fast clone and a **7-day immutability** period.
- Remove temporary privileges and disable SSH after deployment.
- Create a backup job with forward incremental + weekly synthetic full and GFS weekly retention targeting the hardened repository.
- Prove immutability: deletion from the console and from the Linux shell fails.
- Diagnose two faults: a file system without reflink and a job configured as forever forward incremental.

## 2. Scenario

After a security review, Corp must keep at least one immutable copy of every
backup (the second "1" of 3-2-1-1-0). Budget allows one Linux server with local
disks. You build a hardened repository, move the APP01/FS01 backup job to it and
demonstrate to the auditor that a Veeam administrator cannot delete recent
restore points.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| VBR01 | Backup server (from lab 01-01) | Windows Server 2025 + Veeam Backup & Replication v13 (v12 works) | 4 / 8 GB | 1 |
| HV01 | Hyper-V host with nested VMs APP01, FS01 (from lab 01-01) | Windows Server 2025 Datacenter, Hyper-V | 4 / 12 GB | 1 |
| LNXREPO01 | Hardened repository | Ubuntu Server 24.04 LTS (check the supported Linux list for your VBR version) | 2 / 4 GB / 30 GB OS + 200 GB data (`/dev/sdb`) | 1 |
| LAB-SW | Lab segment | Hyper-V private virtual switch | — | 1 |

In production a hardened repository should be a **physical** server: whoever
administers the hypervisor of a virtual repository can bypass immutability by
attaching its disks elsewhere. A VM is acceptable for learning.

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        VBR01["VBR01<br/>10.0.100.40<br/>backup server"]
        HV01["HV01<br/>10.0.100.41<br/>on-host proxy"]
        REPO["LNXREPO01<br/>10.0.100.45<br/>Ubuntu 24.04, XFS reflink<br/>/mnt/veeam-repo1"]
        DC01["DC01 10.0.100.10<br/>DNS + NTP source"]
    end
    VBR01 -- "SSH 22 once (single-use creds)<br/>then 6162 control" --> REPO
    HV01 == "backup data TCP 2500-3300" ==> REPO
    REPO -. "NTP UDP 123" .-> DC01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS / NTP |
|---|---|---|---|---|
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| HV01 | Ethernet | 10.0.100.41/24 | 10.0.100.1 | 10.0.100.10 |
| LNXREPO01 | eth0 (may be `ens*`/`eth0` depending on hypervisor) | 10.0.100.45/24 | 10.0.100.1 | DNS 10.0.100.10, NTP 10.0.100.10 |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | — |

Netplan for LNXREPO01 (`/etc/netplan/50-lab.yaml`, then `netplan apply`):

```yaml
network:
  version: 2
  ethernets:
    eth0:
      addresses: [10.0.100.45/24]
      routes: [{to: default, via: 10.0.100.1}]
      nameservers: {addresses: [10.0.100.10], search: [corp.example.com]}
```

Add `lnxrepo01.corp.example.com` → 10.0.100.45 in DNS on DC01.

## 6. VLAN Table

Not applicable — single untagged server segment. In production place repositories in a dedicated backup VLAN reachable only from proxies and the backup server.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/prepare-hardened-repo.sh](scripts/prepare-hardened-repo.sh) | LNXREPO01 (root, console) | `prepare` / `finalize` / `status` — XFS reflink, user, sudo window, chrony, ufw, SSH lifecycle |
| [scripts/Test-VbrHardenedRepository.ps1](scripts/Test-VbrHardenedRepository.ps1) | VBR01 | Read-only: SSH closed, 6162 open, repository and restore point inventory |

## 8. Implementation Steps

**Task 1 — Install Ubuntu.** Minimal Ubuntu Server 24.04 install, OpenSSH
server enabled during setup (needed only for deployment), static IP per section 5,
second 200 GB disk unformatted. Apply updates: `apt-get update && apt-get -y full-upgrade`.

**Task 2 — Prepare the repository** (on the VM console as root):

```bash
bash prepare-hardened-repo.sh prepare -d /dev/sdb -u veeamrepo -m /mnt/veeam-repo1 \
    -n 10.0.100.10 -s 10.0.100.40 -l 10.0.100.0/24
```

You type the `veeamrepo` password interactively. The script refuses to format a
disk that already has a file system. Check: `bash prepare-hardened-repo.sh status`
→ `reflink=1`, owner `veeamrepo:veeamrepo 700`, user in `sudo` (temporarily).

**Task 3 — Add the hardened repository in VBR** (console on VBR01):

1. *Backup Infrastructure → Managed Servers → Add Server → Linux*: DNS name
   `lnxrepo01.corp.example.com`; credentials → **Single-use credentials for
   hardened repository**: user `veeamrepo`, its password, **Elevate account
   privileges automatically** (sudo). Accept the SSH fingerprint.
2. *Backup Repositories → Add Repository → Direct attached storage → Linux
   (Hardened Repository)*: name `HARDENED-01`, server LNXREPO01, path
   `/mnt/veeam-repo1`, enable **Use fast cloning on XFS volumes**, **Make recent
   backups immutable for 7 days**. Keep per-machine backup files.
3. Mount server: VBR01 (Windows) — needed for file-level restore later.

**Task 4 — Finalize** (on the LNXREPO01 console):

```bash
bash prepare-hardened-repo.sh finalize -u veeamrepo -s 10.0.100.40
```

`veeamrepo` leaves the `sudo` group and SSH is disabled and masked. The backup
server now talks only to the Veeam Data Mover (6162) using certificate-based
trust; it stores no Linux password.

**Task 5 — Create the backup job** (console): *Home → Backup Job → Virtual
machine → Microsoft Hyper-V*: name `BJ-HV-APP`, add APP01 and FS01 from HV01,
repository `HARDENED-01`, retention **7 days**, *Advanced → Backup*: Incremental
with **Create synthetic full backups periodically** on Saturday (do **not**
choose reverse incremental), *Keep certain full backups longer for archival
purposes (GFS)*: weekly 4. Run it now, then run it again to get an increment.

**Task 6 — Prove immutability.**

- Console: *Home → Backups → Disk → BJ-HV-APP → Delete from disk* → the task
  fails and reports the files are immutable until a date 7 days ahead.
- Repository console: `rm /mnt/veeam-repo1/BJ-HV-APP/*/*.vbk` as root →
  `Operation not permitted`; `lsattr` shows the `i` attribute.
- `bash prepare-hardened-repo.sh status` reports the number of immutable files.

**Task 7 — Verify from VBR01:** `.\Test-VbrHardenedRepository.ps1`.

## 9. Verification

| Command | Proves |
|---|---|
| `xfs_info /mnt/veeam-repo1 \| grep -o reflink=1` | Fast clone possible |
| `id -nG veeamrepo` | Only `veeamrepo` — no `sudo` after finalize |
| `systemctl is-enabled ssh.service` | `masked` |
| `chronyc tracking` / `timedatectl` | Clock synchronised to 10.0.100.10 |
| `lsattr /mnt/veeam-repo1/BJ-HV-APP/*/*` | `i` attribute on `.vbk`/`.vib` files |
| `.\Test-VbrHardenedRepository.ps1` on VBR01 | SSH closed, 6162 open, restore points listed |
| Console delete attempt | Refused because of immutability |

## 10. Expected Output

Representative output.

```text
root@lnxrepo01:~# bash prepare-hardened-repo.sh status
Check                        Result
reflink on /mnt/veeam-repo1  reflink=1
owner/mode /mnt/veeam-repo1  veeamrepo:veeamrepo 700
groups of veeamrepo          veeamrepo
ssh.service                  masked
time synchronised            yes
ufw                          Status: active
immutable files (lsattr i)   6

root@lnxrepo01:~# rm /mnt/veeam-repo1/BJ-HV-APP/APP01*/APP01*.vbk
rm: cannot remove '/mnt/veeam-repo1/BJ-HV-APP/APP01.../APP01...vbk': Operation not permitted
```

```text
PS C:\Lab> .\Test-VbrHardenedRepository.ps1
Host           : 10.0.100.45
SSH 22 closed  : True
DataMover 6162 : True

Name : HARDENED-01
Path : /mnt/veeam-repo1

Backup     Name  CreationTime         Type
------     ----  ------------         ----
BJ-HV-APP  APP01 2026-12-03 21:14:09  Increment
BJ-HV-APP  APP01 2026-12-03 20:02:51  Full
BJ-HV-APP  FS01  2026-12-03 21:14:40  Increment
BJ-HV-APP  FS01  2026-12-03 20:03:30  Full
```

Folder names on the repository include the job and machine names plus an ID
(per-machine backup files); they differ per installation.

## 11. Troubleshooting Scenarios

### Fault A — XFS without reflink

- **Break it:** on a fresh 50 GB disk `/dev/sdc` run `mkfs.xfs -m reflink=0 /dev/sdc`, mount it at `/mnt/veeam-repo2`, and try to add it as a second hardened repository.
- **Symptoms:** the wizard reports that fast clone is not available for the path; the hardened repository option cannot be completed (or synthetic fulls would consume full space).
- **Diagnose:** `xfs_info /mnt/veeam-repo2 | grep reflink` → `reflink=0`.
- **Root cause:** reflink is a format-time option; it cannot be switched on later.
- **Fix:** move data off, `mkfs.xfs -f -b size=4096 -m reflink=1,crc=1 /dev/sdc`, remount and add again.

### Fault B — Job set to forever forward incremental on immutable storage

- **Break it:** edit `BJ-HV-APP` → *Advanced → Backup*: clear *Create synthetic full backups periodically* and disable active fulls, and set retention to 3 days.
- **Symptoms:** the console warns about the combination, or once retention is exceeded the job ends with *Warning* — retention/merge cannot process immutable files; the chain keeps growing and space use rises.
- **Diagnose:** job session log (retention step), `lsattr` shows old files still immutable, `df -h /mnt/veeam-repo1` grows every day.
- **Root cause:** forever forward incremental merges the oldest increment into the full, which modifies an immutable file — not allowed. See ticket [TS-VBR-003](../../../../troubleshooting/veeam/TS-VBR-003-hardened-repo-forever-incremental/README.md).
- **Fix:** re-enable weekly synthetic full (fast clone keeps it cheap). Old chains are deleted after both retention and immutability expire.

### Fault C — SSH left enabled and sudo not removed

- **Break it:** skip Task 4.
- **Symptoms:** none visible in Veeam — that is the danger.
- **Diagnose:** `Test-VbrHardenedRepository.ps1` warns *SSH is reachable*; `status` shows `sudo` membership.
- **Fix:** run `finalize`. An attacker with the `veeamrepo` password and sudo could otherwise remove the immutable attribute as root.

## 12. Final Solution

- LNXREPO01: Ubuntu 24.04, `/dev/sdb1` XFS `reflink=1,crc=1` mounted at `/mnt/veeam-repo1` (UUID in fstab), owner `veeamrepo` mode 700, chrony to 10.0.100.10, ufw allowing 6162 and 2500–3300 from 10.0.100.0/24 only, SSH masked, no sudo — [prepare-hardened-repo.sh](scripts/prepare-hardened-repo.sh).
- VBR01: repository `HARDENED-01` (single-use credentials, fast clone, 7-day immutability); job `BJ-HV-APP` forward incremental + weekly synthetic full, 7 days + GFS weekly 4 — verified with [Test-VbrHardenedRepository.ps1](scripts/Test-VbrHardenedRepository.ps1).

## 13. Lessons Learned

- Immutability is a property of the repository, but the **job design** must fit it: forward incremental with periodic full only.
- Single-use credentials plus removed sudo plus disabled SSH is what makes the repository "hardened"; immutability alone is not enough.
- Size immutable storage for retention **plus** immutability **plus** GFS, and remember that chains are deleted only as a whole.
- Protect time and console access: NTP from a trusted source, out-of-band management on an isolated network, physical server in production.
- Keep a second, different-media copy (object storage with Object Lock or tape) — one hardened server is still one site and one box.

> **ملاحظة:** المستودع المُحصَّن لا يكفي وحده؛ يجب إزالة صلاحية sudo وتعطيل SSH بعد الإضافة، وإلا يمكن للمهاجم إزالة خاصية عدم التعديل.

## 14. Cleanup and Reset

1. Immutable backups cannot be deleted before their retention ends — that is the point of the lab. Disable `BJ-HV-APP` and wait until the immutability period has passed, or delete the LNXREPO01 VM (lab only).
2. In the console remove repository `HARDENED-01` from the configuration (*Remove*, not *Delete*), then remove the managed Linux server.
3. If you keep LNXREPO01 for later labs (02-03, 03-01), leave SSH masked and `veeamrepo` without sudo.
4. Or revert VBR01 to its pre-lab checkpoint and delete LNXREPO01.
