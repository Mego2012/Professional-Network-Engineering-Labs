# Lab 01-07 — Encryption at Every Level: Full Disk, Volume, File, Database, Record and Transport, Key Exchange and Key Length

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-01-07-encryption-levels-key-exchange` |
| Track / Module | Security — CompTIA Security+ — [01 General Security Concepts](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation or physical lab hosts |
| Requirements | Ubuntu Server 24.04 LTS VM (free) with cryptsetup, age, OpenSSL 3, Python 3.10+ with `cryptography` and sqlite3; optional Windows 11/Server 2025 evaluation VM with a virtual TPM for BitLocker |
| Exam mapping | CompTIA Security+ SY0-801 — 1.3 (1.3.c, 1.3.e, 1.3.f, 1.3.h) |
| Validation status | `key_exchange.sh` (OpenSSL 3.0.13), `key_length.py`, `record_encryption.py` (Python 3.13, cryptography 50) and the `age` file/database encryption were executed while writing the lab; their output is real. LUKS (needs root and a loop device) and BitLocker steps are static review with representative output |

## 1. Objective

- Apply encryption at each **level** — **full disk**, **partition**, **volume**, **file**, **database** and
  **record** — and state what each level protects against and what it does not (1.3.c).
- Show **key exchange** (X25519 / ECDHE) and why ephemeral exchange gives forward secrecy in **transport**
  encryption; compare TLS 1.2 RSA key transport with ECDHE (1.3.c).
- Relate **algorithms** and **key length** to strength (AES-128/256, RSA 2048/3072, P-256/X25519) (1.3.c).
- Find the **salt** in every key-derivation step (LUKS2 Argon2id, scrypt, PBKDF2) and the **hashing algorithm**
  inside HKDF and the TLS cipher suite (1.3.e, 1.3.h).
- Use cryptsetup, age, OpenSSL and Python as encryption **tools** (1.3.f).
- Diagnose four encryption faults.

## 2. Scenario

An audit of Corp Example's CRM found customer bank details in clear text in four places: on a stolen laptop, in
the nightly database backup, inside the production database (readable by every DBA), and on the wire between the
app and an old reporting server. You must choose the right encryption level for each place, implement it, and
document the key management.

| Exposure | Threat | Level that addresses it |
|---|---|---|
| Stolen laptop | Physical theft, disk removed | Full disk (BitLocker / LUKS) |
| Backup files on a share | Copy of the file | File (age) or database (whole DB file) |
| DBA reads IBANs | Privileged insider, SQL injection reading the table | Record / field level (app-side keys) |
| App ↔ reporting server | Sniffing on the network | Transport (TLS 1.3 with ECDHE) |
| Data volume on a server | Disk returned to vendor, VM image copied | Volume / partition (LUKS) |

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| CRM01 | Ubuntu Server 24.04 VM, 2 GB, one extra 1 GB virtual disk | CRM database host: LUKS volume, record encryption, backups | Yes |
| RPT01 | Any Linux VM with OpenSSL | Reporting server (TLS client) | Yes |
| LT01 (optional) | Windows 11 Enterprise evaluation VM with vTPM | BitLocker full-disk encryption | 90-day evaluation |

## 4. Topology

```mermaid
flowchart LR
    LT["LT01 laptop<br/>BitLocker (full disk)"] -- "HTTPS TLS 1.3" --> APP["CRM01 10.0.100.50<br/>/dev/sdb -> LUKS2 volume /srv/crm<br/>crm.db: iban, notes AES-GCM (record level)"]
    APP -- "TLS 1.3 tcp/8444<br/>ECDHE X25519" --> R["RPT01 10.0.100.51"]
    APP -- "crm.db.age (file / database level)" --> B[("Backup share<br/>10.0.100.60")]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| CRM01 | eth0 | 10.0.100.50/24 | Database and app host |
| RPT01 | eth0 | 10.0.100.51/24 | Reporting server |
| Backup share | eth0 | 10.0.100.60/24 | Any NFS/SMB share or a directory |
| LT01 | eth0 | 10.0.10.60/24 | Laptop |

## 6. VLAN Table

Not applicable — a single host-only network is enough.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/key_exchange.sh](scripts/key_exchange.sh) | X25519 agreement, HKDF, TLS 1.3 handshake, TLS 1.2 RSA vs ECDHE |
| [scripts/key_length.py](scripts/key_length.py) | Brute-force time per key length and comparable strengths |
| [scripts/record_encryption.py](scripts/record_encryption.py) | SQLite CRM with AES-256-GCM field encryption, scrypt key derivation, row binding |
| [scripts/luks_volume.sh](scripts/luks_volume.sh) | LUKS2 volume on the extra disk (or a loop file) mounted on `/srv/crm` |

## 8. Implementation Steps

**Task 1 — Key exchange and transport.**

```bash
bash scripts/key_exchange.sh ~/kx-work
```

Explain: Alice and Bob exchanged only public keys yet hold the same 32-byte secret; HKDF-SHA256 turns it into a
session key. TLS 1.3 always uses an ephemeral (EC)DHE exchange, so a later theft of the server's private key does
not decrypt recorded sessions (forward secrecy). With TLS 1.2 `AES256-GCM-SHA384` there is no `Server Temp Key`:
the client encrypted the premaster secret with the server's RSA key — whoever steals that key can decrypt every
recorded session. Disable such suites on RPT01.

**Task 2 — Key length.** `python3 scripts/key_length.py 1e12`. Why is a 56-bit key (DES) broken but a 128-bit key
safe against brute force? Why does RSA need 3072 bits for the same strength as AES-128?

**Task 3 — Volume/partition encryption on CRM01.**

```bash
sudo bash scripts/luks_volume.sh /dev/sdb        # or: sudo bash scripts/luks_volume.sh loop
sudo cryptsetup luksDump /dev/sdb | grep -E 'Version|Cipher|Key:|PBKDF|Salt|Memory' | head -12
```

The data key (volume master key) is random; your passphrase only unlocks a key slot through Argon2id with its own
**salt**. Add a second key slot for the recovery officer (`cryptsetup luksAddKey`), then back up the LUKS header
(`cryptsetup luksHeaderBackup`). Note the difference: a **partition** (/dev/sdb1) or a whole **volume** can be
encrypted; **full-disk** encryption also covers the OS volume and needs pre-boot unlock (TPM, PIN, passphrase).

**Task 4 — Full disk on LT01 (optional, Windows).** `manage-bde -on C: -RecoveryPassword` then
`manage-bde -status C:` and `manage-bde -protectors -get C:`. Store the recovery password in AD/Entra ID — the
key-escrow idea from lab 01-02. Explain why full-disk encryption does nothing once the laptop is booted and
logged in.

**Task 5 — Record/field level.**

```bash
pip install cryptography                         # or: sudo apt install python3-cryptography
read -rsp 'Field passphrase: ' LAB_DB_PASSPHRASE; export LAB_DB_PASSPHRASE; echo
python3 scripts/record_encryption.py init /srv/crm/crm.db
python3 scripts/record_encryption.py load /srv/crm/crm.db
python3 scripts/record_encryption.py raw  /srv/crm/crm.db        # the DBA's view
python3 scripts/record_encryption.py show /srv/crm/crm.db        # the application's view
grep -c XX00LAB /srv/crm/crm.db                                   # 0: no plaintext IBAN in the file
```

Then copy row 1's encrypted IBAN into row 2 with `sqlite3` (`UPDATE customer SET iban=(SELECT iban FROM customer
WHERE id=1) WHERE id=2;`) and run `show` again: AES-GCM with the row id as associated data refuses the moved
ciphertext. Note that `name` and `email` remain searchable plaintext — record-level encryption is selective.

**Task 6 — File and database level for backups.**

```bash
age-keygen -o ~/backup.key                        # keep this key OFF the CRM server (escrow it)
age -r "$(age-keygen -y ~/backup.key)" -o /mnt/backup/crm-$(date +%F).db.age /srv/crm/crm.db
age -d -i ~/backup.key /mnt/backup/crm-$(date +%F).db.age | cmp - /srv/crm/crm.db && echo restore-ok
```

The age header line `-> X25519 ...` is the same key exchange as Task 1: age wraps a random file key for the
recipient's public key, then encrypts the file with ChaCha20-Poly1305.

**Task 7 — Map salts and hashes.** For LUKS, scrypt (Task 5), OpenSSL `enc -pbkdf2` (lab 01-03), HKDF and the TLS
suite `TLS_AES_256_GCM_SHA384`, write which salt or hash is used and why.

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Both sides derive the same X25519 secret; TLS 1.3 shows `Server Temp Key: X25519` | `key_exchange.sh` |
| 2 | RPT01 refuses TLS 1.2 RSA key-transport suites | `openssl s_client -tls1_2 -cipher AES256-GCM-SHA384` fails |
| 3 | `/srv/crm` is a mounted `crypt` device; after `cryptsetup close` the disk shows only random data | `lsblk -f`, `sudo strings /dev/sdb \| grep -c XX00LAB` = 0 |
| 4 | Two LUKS key slots and a header backup exist | `luksDump` |
| 5 | DBA view shows no IBAN; app view decrypts; a moved ciphertext fails integrity | `record_encryption.py raw/show` |
| 6 | The backup decrypts byte-identical with the escrowed age key only | `cmp` |

## 10. Expected Output

Real output:

```text

=== 1. Diffie-Hellman style key agreement with X25519: both sides derive the same secret ===
alice: 654ad635d44c84a5f3b092d393a4a812e75be613f7dc121dbcb6d85f0053ee0b
bob  : 654ad635d44c84a5f3b092d393a4a812e75be613f7dc121dbcb6d85f0053ee0b
shared secret identical; only public keys crossed the network

=== 2. Derive a 256-bit session key from the shared secret (HKDF-SHA256) ===
session key: f13dd35a612a13453ab992914cc59eb76bbea785d759cb6a6a825d2df9eafdeb

=== 3. TLS 1.3 handshake: ephemeral ECDHE key exchange, AEAD cipher ===
New, TLSv1.3, Cipher is TLS_AES_256_GCM_SHA384
Peer signature type: ECDSA
Server Temp Key: X25519, 253 bits

=== 4. TLS 1.2 with static RSA key transport (no forward secrecy) vs ECDHE ===
AES256-GCM-SHA384              Server Temp Key: none (client encrypts the premaster secret with the server's RSA key)
ECDHE-RSA-AES256-GCM-SHA384    Server Temp Key: X25519, 253 bits

$ python3 scripts/key_length.py 1e12
Average brute-force time at 1e+12 guesses/s (half the key space):
   40-bit key  549.8 ms
   56-bit key  0.4 days
   64-bit key  106.8 days
   80-bit key  1.92e+04 years
  112-bit key  8.23e+13 years
  128-bit key  5.39e+18 years
  256-bit key  1.83e+57 years

Comparable strengths (security bits / symmetric / RSA-DH modulus / ECC):
   80  2TDEA (retired)      RSA  1024  ECC 160-223
  112  3TDEA (deprecated)   RSA  2048  ECC 224-255
  128  AES-128              RSA  3072  ECC 256-383
  192  AES-192              RSA  7680  ECC 384-511
  256  AES-256              RSA 15360  ECC 512+

$ python3 scripts/record_encryption.py raw crm.db
1 Lena Ortiz  lena@example.com  iban=0x6EE78059A34DFE3B5AF5... (51 bytes)
2 Sam Okafor  sam@example.com   iban=0x80219624D97F1E573313... (51 bytes)
3 Mei Tanaka  mei@example.com   iban=0x64515314240E9F572009... (51 bytes)
$ python3 scripts/record_encryption.py show crm.db
1 Lena Ortiz  XX00LAB0000000000000001  prefers e-mail
2 Sam Okafor  XX00LAB0000000000000002  VIP - call before delivery
3 Mei Tanaka  XX00LAB0000000000000003  disputed invoice 2026-118
$ grep -c XX00LAB crm.db ; grep -c Lena crm.db
0
1
$ python3 scripts/record_encryption.py show crm.db      # after copying row 1's IBAN into row 2
1 Lena Ortiz  XX00LAB0000000000000001  prefers e-mail
2 Sam Okafor  <integrity check failed> VIP - call before delivery
3 Mei Tanaka  XX00LAB0000000000000003  disputed invoice 2026-118
$ LAB_DB_PASSPHRASE=wrong python3 scripts/record_encryption.py show crm.db | head -1
1 Lena Ortiz  <integrity check failed> <integrity check failed>

$ head -c 120 crm.db.age
age-encryption.org/v1
-> X25519 qNDlleCBPVxZPdsFIpRN0czKumLW38BZbMpmUzK5aUY
sGgAHofM3OoWdYnj9yJ94fhscKyyVV/rbpe5klLmoCM
$ age -d -i backup.key crm.db.age | cmp - crm.db && echo "decrypted database identical"
decrypted database identical
```

Representative LUKS output:

```text
$ sudo cryptsetup luksDump /dev/sdb | grep -E 'Version|cipher:|PBKDF|Salt' | head -6
Version:        2
        cipher: aes-xts-plain64
        PBKDF:      argon2id
        Salt:       5d 1a 9c 0e 77 b2 ...
$ lsblk -f /dev/sdb
NAME        FSTYPE      FSVER LABEL MOUNTPOINTS
sdb         crypto_LUKS 2
└─crmdata   ext4        1.0         /srv/crm
```

## 11. Troubleshooting Scenarios

| # | Inject | Symptom |
|---|---|---|
| F1 | `cryptsetup luksKillSlot /dev/sdb 0` after losing the recovery passphrase, then reboot | Volume cannot be opened |
| F2 | Run `record_encryption.py init` again on the existing database | `init` fails, and if you delete the `meta` row and re-run, every field shows *integrity check failed* |
| F3 | On RPT01 allow only `-cipher AES256-GCM-SHA384 -tls1_2` | Connection works, but a "decrypt recorded traffic" exercise with the server key succeeds |
| F4 | Store `backup.key` in `/srv/crm/` next to the database | Backups "encrypted" but the key travels with them |

<details><summary>Answer key</summary>

| # | Root cause | Fix / lesson |
|---|---|---|
| F1 | All key slots gone — the master key is unrecoverable by design | Keep two slots (user + recovery) and a header backup stored off the disk; test recovery before you need it |
| F2 | A new random salt means a different derived key; old ciphertexts no longer decrypt | Never regenerate KDF salts for existing data; version keys and re-encrypt deliberately (key rotation procedure) |
| F3 | Static RSA key transport has no forward secrecy | Allow only TLS 1.3 or TLS 1.2 ECDHE suites (`-cipher ECDHE+AESGCM -ciphersuites TLS_AES_256_GCM_SHA384`) |
| F4 | Key stored with the data defeats file-level encryption | Separate key custody (escrow / KMS / HSM); the backup operator has the public key only |

</details>

## 12. Final Solution

| Exposure | Implemented control | Algorithm / key |
|---|---|---|
| Laptop | BitLocker (XTS-AES-128/256) with TPM + recovery password escrowed | Full disk |
| Server data disk | LUKS2 `aes-xts-plain64`, Argon2id key slots (user + recovery), header backup | Volume |
| Database file in backups | age (X25519 + ChaCha20-Poly1305), private key held by backup officer | File / database |
| IBAN and notes columns | AES-256-GCM, scrypt-derived key, row-bound associated data | Record / field |
| App ↔ reporting | TLS 1.3 / TLS 1.2 ECDHE only | Transport |

Scripts: [scripts/luks_volume.sh](scripts/luks_volume.sh), [scripts/record_encryption.py](scripts/record_encryption.py),
[scripts/key_exchange.sh](scripts/key_exchange.sh).

## 13. Lessons Learned

- Each level protects one state of the data against one kind of attacker; none covers everything.
- Full-disk and volume encryption protect data at rest when powered off — not against a logged-in attacker.
- Record-level encryption protects against privileged readers but complicates search and indexing.
- Forward secrecy comes from ephemeral key exchange, not from the certificate.
- Key management (slots, escrow, separation from data, rotation) decides whether encryption helps or destroys data.

## 14. Cleanup and Reset

```bash
unset LAB_DB_PASSPHRASE
sudo umount /srv/crm; sudo cryptsetup close crmdata
sudo wipefs -a /dev/sdb            # or: sudo losetup -d /dev/loopN; rm /var/tmp/crm-volume.img
sudo sed -i '/crmdata/d' /etc/crypttab /etc/fstab
rm -rf ~/kx-work ~/backup.key /mnt/backup/crm-*.db.age
```

On LT01: `manage-bde -off C:` or revert the VM snapshot.
