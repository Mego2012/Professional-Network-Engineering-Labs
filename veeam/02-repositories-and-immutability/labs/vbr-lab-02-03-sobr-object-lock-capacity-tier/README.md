# Lab 02-03 — Scale-Out Backup Repository with an Object Lock Capacity Tier on MinIO: Copy, Move, Immutability and a Deletion Attack

**Scope:** Exam — VMCE+ (VBR v13). Most steps also work on v12; the immutability options of the capacity tier changed in 13.2.

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-02-03-sobr-object-lock-capacity-tier` |
| Track / Module | Veeam — [02 Repositories and Immutability](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — integrates object storage, scale-out repositories and security controls |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VBR v13 with the free 30-day trial licence (SOBR cmdlets list Enterprise editions); MinIO community server and `mc` built from source (repository archived — lab use only) or Ceph RGW; Ubuntu Server 24.04 (free); Windows Server evaluation (180-day, free) — details in section 3 |
| Exam mapping | VMCE+ 1.1 Data protection strategy; 1.9 Recoverability with immutable repositories; 1.10 Security concepts |
| Validation status | Static review — scripts checked with `bash -n`, ShellCheck and the PowerShell parser only; not executed |

## 1. Objective

- Deploy S3-compatible object storage with TLS, an **Object Lock** bucket and a **bucket-scoped access key** for Veeam.
- Add it to VBR as an immutable S3-compatible object storage repository.
- Build scale-out repository **SOBR-LAB**: performance tier `REPO-REFS` (lab 02-02) and a capacity tier in **copy** mode (immediate second copy) and **move** mode (offload of inactive chains), with capacity-tier encryption.
- Measure: time until a new restore point exists in object storage, objects created, immutability expiry.
- Attack your own backups: try to delete restore points as a Veeam administrator and as the S3 access key; both must fail.
- Restore from the capacity tier while the performance extent is unavailable.
- Update the 3-2-1-1-0 scorecard from lab 02-02 with evidence.

## 2. Scenario

The scorecard from lab 02-02 showed that Corp has no second medium, no offsite copy and no immutable copy. Budget
approves an object storage system in the second server room. You design it so that a stolen Veeam console session or
a stolen S3 key cannot delete recent backups, and you prove it to the auditor with a controlled "attack".

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| VBR01 | Backup server, gateway for object storage, performance extent E: (ReFS) | Windows Server 2025 evaluation + VBR v13 (trial licence) | 4 / 8 GB / 80 GB + E: 100 GB | 1 |
| HV01 | Hyper-V host with nested APP01 | Windows Server 2025 Datacenter evaluation | 4 / 12 GB / 200 GB | 1 |
| MINIO01 | Object storage | Ubuntu Server 24.04 LTS + MinIO server and `mc` built from source | 2 / 4 GB / 30 GB + 200 GB (`/dev/sdb`) | 1 |
| DC01 | DNS, NTP | Windows Server 2025 evaluation | 2 / 4 GB / 60 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch | — | 1 |

**About MinIO (read this):** the MinIO community edition is AGPLv3 open source, but upstream stopped publishing
binaries in 2025 and archived the community repository in 2026, so there are **no further security fixes**. In this
lab you build a tagged release from source on an isolated lab segment only, and never expose it to the Internet or
use it for production data. A production design would use a supported S3-compatible system with Object Lock (Veeam
publishes a *Veeam Ready – Object with Immutability* list). Ceph RGW (open source, supports Object Lock) is a free
alternative for this lab; the Veeam steps are the same. **Licence:** the free 30-day VBR trial (scale-out repository
features are listed for Enterprise editions in the PowerShell reference; check Community Edition limits on veeam.com).

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>DNS, NTP"]
        HV01["HV01 10.0.100.41<br/>APP01"]
        VBR01["VBR01 10.0.100.40<br/>SOBR-LAB:<br/>performance REPO-REFS (E:)<br/>gateway to object storage"]
        MINIO01["MINIO01 10.0.100.49<br/>MinIO HTTPS 9000 (S3)<br/>console 9001<br/>bucket veeam-sobr (Object Lock)"]
    end
    HV01 == "backup data 2500-3300" ==> VBR01
    VBR01 == "S3 API HTTPS 9000<br/>copy + offload" ==> MINIO01
    MINIO01 -- "eth0 - LAB-SW:port11" --- SEG
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Name |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | dc01.corp.example.com |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 | vbr01.corp.example.com |
| HV01 | Ethernet | 10.0.100.41/24 | 10.0.100.1 | 10.0.100.10 | hv01.corp.example.com |
| MINIO01 | eth0 | 10.0.100.49/24 | 10.0.100.1 | 10.0.100.10 | minio01.corp.example.com |

## 6. VLAN Table

Not applicable in the lab (one segment). In production, object storage sits in a storage VLAN reachable only from
gateway servers on TCP 443/9000, and its management console only from an admin jump host.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/setup-minio-objectlock.sh](scripts/setup-minio-objectlock.sh) | MINIO01 | `server`: XFS disk, TLS certificate, systemd service, firewall; `bucket`: Object Lock bucket, bucket-scoped policy and Veeam access key; `status`: read-only checks |
| [scripts/Test-VbrCapacityTier.ps1](scripts/Test-VbrCapacityTier.ps1) | VBR01 | Read-only: TLS endpoint and certificate thumbprint, SOBR and capacity extent, newest restore points, offload sessions |

## 8. Implementation Steps

**Task 1 — Build MinIO (isolated lab only).** On MINIO01 (Ubuntu 24.04), install the Go version required by the
`go.mod` of the release you check out (from go.dev), then build server and client from the archived upstream
repositories at a **release tag** (not a random commit):

```bash
git clone https://github.com/minio/minio.git && cd minio && git tag --list 'RELEASE.*' | tail -n 3
git checkout <newest RELEASE tag>   # record the tag in your notebook
go build -o minio . && sudo install -m 0755 minio /usr/local/bin/minio
# same for the client: https://github.com/minio/mc -> /usr/local/bin/mc
```

**Task 2 — Server, TLS and firewall.** `sudo ./setup-minio-objectlock.sh server -d /dev/sdb`. Type the root password
when asked (it is stored only in `/etc/default/minio`, mode 600). Check: `systemctl status minio`,
`ss -tlnp | grep -E ':900[01]'`, `sudo ufw status numbered`. Create the DNS record on DC01:
`Add-DnsServerResourceRecordA -ZoneName corp.example.com -Name minio01 -IPv4Address 10.0.100.49 -CreatePtr`.

**Task 3 — Bucket with Object Lock and a least-privilege key.** `./setup-minio-objectlock.sh bucket`. `mc` asks for
the root keys once; the script creates bucket `veeam-sobr` **with lock** (Object Lock can only be enabled when the
bucket is created), a policy that allows only that bucket, and access key `veeam-sobr`. Do **not** set a default
retention on the bucket — Veeam sets retention per object. Explain in one sentence why Veeam must never receive the
MinIO root credential.

**Task 4 — Object storage repository.** VBR console: *Backup Repositories → Add Repository → Object storage → S3
Compatible*:

- Name `OBJ-MINIO01`; service point `https://minio01.corp.example.com:9000`; region `us-east-1`; credentials: add
  access key `veeam-sobr` and its secret (stored encrypted in the configuration database).
- When the certificate warning appears, compare the thumbprint with `openssl x509 -in /home/minio-user/.minio/certs/public.crt -noout -fingerprint -sha1` on MINIO01 before trusting it.
- Gateway server: VBR01. Bucket `veeam-sobr`, folder `vbr01`.
- **Make recent backups immutable**: 14 days (in 13.2+ choose whether immutability follows job retention or a minimum period — use the minimum period of 14 days here and note the alternative).

**Task 5 — SOBR-LAB.** *Add Scale-out Repository*: name `SOBR-LAB`, performance extent `REPO-REFS`, placement policy
**Data locality** (keeps fast clone), capacity tier `OBJ-MINIO01` with **Copy backups to object storage as soon as
they are created** and **Move backups to object storage as they age out of the operational restore window** = 7
days, **Encrypt data uploaded to object storage** (new password; store it in the password manager). PowerShell
equivalent for review (the console is fine):

```powershell
$perf = Get-VBRBackupRepository -Name 'REPO-REFS'
$obj  = Get-VBRObjectStorageRepository -Name 'OBJ-MINIO01'
$key  = Get-VBREncryptionKey -Description 'SOBR-LAB capacity tier'
Add-VBRScaleOutBackupRepository -Name 'SOBR-LAB' -PolicyType DataLocality -Extent $perf -UsePerVMBackupFiles `
    -EnableCapacityTier -ObjectStorageRepository $obj -EnableCapacityTierCopyPolicy -EnableCapacityTierMovePolicy `
    -OperationalRestorePeriod 7 -EnableCapacityTierEncryption -CapacityTierEncryptionKey $key
```

(`Get-VBREncryptionKey` returns the password you created in *Manage passwords*; it is not typed into the script.)

**Task 6 — Protect APP01 and measure.** Point a new job `BJ-SOBR-APP01` (APP01, 14 restore points, weekly synthetic
full) at `SOBR-LAB` and run it. Measure:

1. Time from job end to the end of the **copy to capacity tier** session (*History → System*).
2. Objects created: `./setup-minio-objectlock.sh status` (object count and a sample object's retention mode/date).
3. In the console, the backup under *Backups → Capacity tier* and its **Immutable until** date (≈ now + 14 days + block generation).

**Task 7 — Deletion attack (1.9, 1.10).** Record each result:

| Attack | Command / action | Expected |
|---|---|---|
| Veeam administrator deletes the backup | *Backups → Capacity tier → BJ-SOBR-APP01 → Delete from disk* | Refused for immutable data |
| Stolen S3 key deletes objects | On a Linux client: `mc alias set stolen https://minio01.corp.example.com:9000 veeam-sobr` (type the secret), then `mc rm --recursive --force --versions --insecure stolen/veeam-sobr/vbr01/` | Locked object versions are not deleted (errors per object) |
| Shorten retention | `mc retention set --insecure GOVERNANCE 1d stolen/veeam-sobr/<object>` | Refused: the lock mode set by Veeam cannot be shortened |

Then count the objects again — the number must not have decreased.

**Task 8 — Restore from the capacity tier.** Put extent `REPO-REFS` into **maintenance mode**. Restore one file from
APP01's latest restore point (*Restore guest files*). The restore must read from object storage; note the duration.
Take the extent out of maintenance mode.

**Task 9 — Scorecard update (1.1).** Re-score 3-2-1-1-0 from lab 02-02 with the new evidence (copies, media, offsite,
immutable). Which digit is still not met, and which module closes it?

**Task 10 — Verify:** `.\Test-VbrCapacityTier.ps1 | Format-Table -AutoSize` on VBR01.

## 9. Verification

| # | Criterion | Check |
|---|---|---|
| 1 | MinIO answers HTTPS on 9000 with the certificate you trusted | Script rows `TLS 9000`, `Thumbprint` |
| 2 | Bucket has Object Lock enabled, versioning enabled | `setup-minio-objectlock.sh status` |
| 3 | `SOBR-LAB` has `REPO-REFS` and capacity extent `OBJ-MINIO01` | Script rows `SOBR`, `Capacity extent` |
| 4 | Every restore point of `BJ-SOBR-APP01` also exists in the capacity tier (copy mode) within one copy session | Console *Backups → Capacity tier*; script row `Offload/copy sessions` |
| 5 | All three deletion attempts fail; object count unchanged | Task 7 table |
| 6 | File restored from capacity tier with performance extent in maintenance mode | Restore session log; `Get-FileHash` matches |
| 7 | Scorecard: 3, 2, 1, 1 met with evidence; remaining gap named | Peer review |

## 10. Expected Output

Representative output.

```text
$ ./setup-minio-objectlock.sh status
--- Object Lock configuration
Object locking is enabled for lab/veeam-sobr (no default retention)
--- Versioning
lab/veeam-sobr versioning is enabled
--- Objects (current versions)
1873
--- Sample object retention
COMPLIANCE mode, expiring 2027-01-09T21:14:03Z

PS C:\Lab> .\Test-VbrCapacityTier.ps1 | Format-Table -AutoSize
Check                  Target                         Passed Detail
-----                  ------                         ------ ------
TLS 9000               minio01.corp.example.com       True   reachable
Thumbprint             minio01.corp.example.com       True   3F2A...91C0
SOBR                   SOBR-LAB                       True   extents: REPO-REFS
Capacity extent        SOBR-LAB                       True   OBJ-MINIO01
Restore points         BJ-SOBR-APP01                  True   3 point(s), newest 2026-12-21 22:03
Offload/copy sessions  SOBR-LAB                       True   2 session(s) in 24 h
```

## 11. Troubleshooting Scenarios

### Fault A — "Bucket does not support immutability"

- **Break it:** create bucket `veeam-nolock` without `--with-lock` and point a new object repository with immutability at it.
- **Symptoms:** the repository wizard reports that Object Lock/versioning is not enabled on the bucket.
- **Diagnose:** `mc retention info --default lab/veeam-nolock` → lock not enabled.
- **Root cause:** S3 Object Lock must be enabled at bucket creation; it cannot be added later on most implementations.
- **Fix:** create a new bucket with lock; delete the unlocked one.

### Fault B — Copy to capacity tier fails with access denied

- **Break it:** remove `s3:PutObjectRetention` from the policy (`mc admin policy create lab veeam-sobr-policy <edited.json>` overwrites it).
- **Symptoms:** offload/copy session fails; objects may be written without retention or not at all.
- **Diagnose:** session log shows the S3 error; `mc admin policy info lab veeam-sobr-policy`.
- **Fix:** restore the full policy. Lesson: least privilege still needs the retention actions — test with the real workload.

### Fault C — TLS and time

- **Break it:** regenerate the MinIO certificate (new thumbprint) or move MINIO01's clock 2 days ahead (`timedatectl set-ntp false; date -s '+2 days'`).
- **Symptoms:** certificate-changed warning / failed connection; with clock skew, S3 requests are rejected (signature time skew).
- **Fix:** re-trust only after checking the new thumbprint; re-enable NTP (`timedatectl set-ntp true`) and check `chronyc tracking`.

## 12. Final Solution

- MINIO01: MinIO (tag recorded), HTTPS 9000/9001 with self-signed SAN certificate, ufw (9000 only from VBR01), bucket `veeam-sobr` with Object Lock, policy `veeam-sobr-policy`, access key `veeam-sobr` — [setup-minio-objectlock.sh](scripts/setup-minio-objectlock.sh).
- VBR01: `OBJ-MINIO01` (14-day immutability), `SOBR-LAB` (data locality, `REPO-REFS`, capacity tier copy + move after 7 days, encrypted), job `BJ-SOBR-APP01` — verified with [Test-VbrCapacityTier.ps1](scripts/Test-VbrCapacityTier.ps1).

## 13. Lessons Learned

- Immutability on object storage needs three things: a bucket created with Object Lock, a Veeam repository with immutability enabled, and correct time on both sides.
- Copy mode gives the second, offsite, immutable copy right away; move mode only saves performance-tier space — they solve different problems.
- Least privilege matters twice: Veeam gets a bucket-scoped key, and that key still cannot delete locked versions.
- Capacity-tier encryption protects data at the provider; losing that password loses the copy — store it like the configuration backup password.
- Open-source components need a support and patch story; an archived project is acceptable for a lab, not for production.

## 14. Cleanup and Reset

1. Disable and delete job `BJ-SOBR-APP01`. Locked objects cannot be deleted before their retention ends: either leave MINIO01 running until then, or delete the whole MINIO01 VM (lab data is disposable).
2. Remove `SOBR-LAB` (performance extent `REPO-REFS` becomes a normal repository again), then `OBJ-MINIO01`, then the stored S3 credential and the capacity-tier password in *Manage passwords*.
3. On MINIO01: `sudo systemctl disable --now minio`, or delete the VM; remove the DNS record `minio01`.
4. Revert VBR01 and HV01 to `post-lab-02-02` if you want a clean start.
