# TS-VBR-004 — Rebuilt backup server cannot restore encrypted backups: password unknown

| Item | Value |
|---|---|
| Domain | Backup and recovery (Veeam Backup & Replication) |
| Difficulty | Advanced |
| Systems | VBR01 (reinstalled), LNXREPO01 (HARDENED-01), EM01 (Veeam Backup Enterprise Manager, 10.0.100.43) — VBR v12/v13 |
| Related lab | [Lab 03-01 — Hyper-V VM Backup with AAP, Agent and Backup Copy](../../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-01-hyperv-and-agent-backup/README.md) |
| Related module | [Veeam 06 — Security, Monitoring and Automation](../../../veeam/06-security-monitoring-and-automation/README.md) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
flowchart LR
    VBR01["VBR01 10.0.100.40<br/>REINSTALLED - empty config"]
    REPO["LNXREPO01 10.0.100.45<br/>HARDENED-01<br/>encrypted backups (AES-256)"]
    EM01["EM01 10.0.100.43<br/>Enterprise Manager<br/>keyset (password loss protection)"]
    VBR01 -- "rescan / import" --> REPO
    VBR01 -. "key restore request / response" .-> EM01
```

> **Ticket #8240 (Incident, P1):** "VBR01 was reinstalled after its system disk
> died. We re-added the hardened repository and see all backups, but every
> restore asks for a password. Hint: *the usual one*. The admin who set it left
> in October. FS01 needs a file restore today."

## Symptoms

| Works | Does not work |
|---|---|
| Rescan of HARDENED-01; backups appear under *Backups → Disk (Encrypted)* | Any restore, browse or copy of those backups — password required |
| New unencrypted test jobs on the rebuilt server | Configuration restore: the old configuration backup was on the failed C: drive |
| Enterprise Manager EM01 web UI is reachable | Every password guess for "the usual one" is rejected |

## Diagnostic Commands

**1. What VBR sees** (VBR01, after re-adding the repository)

Console: *Home → Backups → Disk (Encrypted) → BJ-HV-AAP* (lock icon) → *Specify
Password* shows the hint `the usual one`.

```powershell
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server localhost -Credential (Get-Credential)
Get-VBRBackup | Select-Object Name, JobName, IsEncrypted        # property name may differ per version
Get-VBREncryptionKey                                           # empty - the rebuilt DB has no keys
```

**2. Is there a configuration backup with the keys?** The old job wrote to
`C:\Backup` on the failed disk, and it was **unencrypted** — even if found it
would not contain passwords or keys (see
[broken/encryption-inventory.json](broken/encryption-inventory.json)).

**3. Was password loss protection active?** On EM01 (web UI): the backup server
VBR01 was connected on 2026-06-14; job encryption was enabled on 2026-07-02 —
*after* the connection, so the backups also carry the Enterprise Manager
keyset. Check that the Enterprise Manager keyset that was active then still
exists (Enterprise Manager → configuration → key management).

**4. Is VBR01 (reinstalled) connected to the same Enterprise Manager?**
Enterprise Manager → *Backup servers* → add/re-add VBR01 if missing.

## Root Cause Analysis

The data is intact but locked by AES-256 encryption with a password that only
one person knew. Three safety nets were missing or broken: (1) the password was
not in the team vault, (2) the configuration backup — which would have restored
the key into the new database — was unencrypted (so it never contained keys)
and stored on the same server that failed, and (3) nobody had tested a restore
on a rebuilt server. Veeam has no back door: without the password the only
remaining path is **Enterprise Manager password loss protection**, available
because VBR01 was connected to Enterprise Manager *before* encryption was
enabled, so each encrypted backup also embeds a key protected by the Enterprise
Manager keyset.

## Correction

**Recover the data (password loss protection):**

1. Connect the rebuilt VBR01 to EM01 (Enterprise Manager → *Backup servers → Add*).
2. On VBR01: *Backups → Disk (Encrypted) → BJ-HV-AAP → Specify Password →*
   **I have lost the password** (wording varies by version). VBR generates a
   **key restore request** (text block).
3. An Enterprise Manager administrator processes the request in Enterprise
   Manager's **encryption key restore** wizard and returns the **response** text.
4. Paste the response on VBR01 → the backup is unlocked; restore FS01's files.
5. Immediately create a **new** key with a vault-stored password and re-encrypt
   going forward (active full or new chain on next run) —
   [fixed/Register-VbrEncryptionKey.ps1](fixed/Register-VbrEncryptionKey.ps1).

**Close the gaps:** [fixed/encryption-policy.json](fixed/encryption-policy.json)

- Encrypted configuration backup to REPO02 (another server) plus an offsite copy.
- Every encryption password in the vault with two owners; hint = vault entry name.
- Back up the Enterprise Manager keyset offline; test key restore twice a year.
- Evaluate a supported **KMS** integration as an alternative (check your version).

If Enterprise Manager had **not** been connected before the backups were
encrypted, the backups would be unrecoverable — the only options would be older
unencrypted copies (e.g. tape) or recreating the data.

## Verification

| Check | Expected |
|---|---|
| Console *Backups → Disk* | BJ-HV-AAP backups unlocked (browse/restore possible) |
| File restore of FS01 | Files restored and opened by the user |
| `Get-VBREncryptionKey` | New key with description referencing the vault entry |
| Next job run | Uses the new key; job `Success` |
| Configuration backup settings | Encrypted, target REPO02-CFG; `.bco` present on REPO02 |
| Test in isolated VM (lab 06-01) | Configuration restore includes keys and credentials |

## Lessons Learned

- Encryption without key management is a self-inflicted ransomware attack.
- Connect the backup server to Enterprise Manager (or KMS) **before** enabling encryption; test the key restore.
- Encrypt the configuration backup and keep it off the backup server — it is what carries the keys into a rebuilt server.
- Store passwords in a vault with more than one owner; a hint should point to the vault, never to someone's memory.

> **ملاحظة:** لا يوجد باب خلفي في Veeam؛ بدون كلمة المرور أو حماية Enterprise Manager أو KMS تصبح النسخ المشفّرة غير قابلة للاستعادة.
