# Lab 05-07 — From Standards to Baselines: Compliance as Code, Exceptions and Functional Tests

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-05-07-standards-to-baselines-compliance-as-code` |
| Track / Module | Security — CompTIA Security+ — [05 Security Program Management and Oversight](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 240 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation (GNS3 optional) |
| Requirements | Ubuntu 24.04 analyst VM (Python 3, Ansible, OpenSSL, nmap) and Ubuntu Server 24.04 (nginx, nftables, auditd) — all free |
| Exam mapping | CompTIA Security+ SY0-801 V8 — 5.1.a, 5.1.b, 5.1.c, 5.1.e, 5.5.a, 5.5.f |
| Validation status | Static review — `baseline_check.py` was run here on the drifted copy and on a remediated copy, `nft -c` checked the remediated ruleset, and the TLS functional test was run against a local `openssl s_server`; the Ansible playbook and SRV01 were not executed |

## 1. Objective

- Translate **standards** (passwords, encryption, Linux baseline) into a machine-readable **baseline** and
  explain how a **benchmark** guideline is tailored into it.
- Audit a server against the baseline, including the subtle OpenSSH first-match rule.
- Run a **procedure** (runbook) for remediation with change control and an Ansible playbook.
- Handle a deviation with a formal **exception** under the information security **policy**.
- Prove controls with **functional tests** and keep tamper-evident **evidence** (hashes, timestamps).

## 2. Scenario

SRV01 hosts the Example Logistics (fictional) customer portal. It was built from a cloud image two years ago
and hand-hardened. The new Linux baseline (STD-003, lab 05-01) plus the password (STD-001) and encryption
(STD-002) standards now apply. An auditor will ask for evidence that the server complies *and keeps complying*.
You will express the standards as code, measure the drift, remediate through a runbook and record the one
exception the CISO approved.

**Tailoring decisions already taken by the CISO** (the guideline → standard step):

| Benchmark-style recommendation | Company decision | Reason |
|---|---|---|
| Expire passwords after a fixed number of days | **Not adopted**: `PASS_MAX_DAYS 99999` (no forced periodic change) | STD-001 follows current authentication guidance: change on evidence of compromise, not on a calendar |
| Forward audit events through the audisp syslog plugin | **Adopted with exception** on SRV01 | The SIEM agent already ships `audit.log` |
| Disable TLS 1.0/1.1 | Adopted | STD-002, RFC 8996 |

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty | Free option |
|---|---|---|---|---|---|
| ANALYST01 | Compliance engineer | Ubuntu 24.04 LTS Desktop + `ansible`, `openssl`, `nmap`, Python 3 | 2 / 4 GB | 1 | Yes |
| SRV01 | Web server | Ubuntu Server 24.04 LTS + `nginx nftables auditd audispd-plugins` | 1 / 2 GB | 1 | Yes |
| GRC-NET | Server segment | VirtualBox internal network / Hyper-V private switch | — | 1 | Yes |

## 4. Topology

```mermaid
flowchart LR
    A["ANALYST01<br/>10.0.105.10/24<br/>Ansible, baseline_check.py"] -- "SSH 22 (key) / HTTPS 443" --- N(("GRC-NET<br/>10.0.105.0/24"))
    S["SRV01 portal<br/>10.0.105.30/24<br/>nginx, nftables, auditd"] --- N
    T["NTP 10.0.105.5<br/>(internal time source,<br/>simulated or any lab host)"] --- N
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ANALYST01 | ens3 | 10.0.105.10/24 | Engineer |
| SRV01 | ens3 | 10.0.105.30/24 | Server under audit |
| NTP | — | 10.0.105.5 | Internal NTP named by the baseline (optional host) |

## 6. VLAN Table

Not applicable — single untagged server segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/baseline_check.py](scripts/baseline_check.py) | Baseline engine: sshd first-match, key/value and regex checks, exceptions, JSON evidence with SHA-256 |
| [data/baseline-std003.json](data/baseline-std003.json) | Baseline BL-LNX-001: ten controls traced to STD-001/002/003 |
| [data/sample-host/etc/](data/sample-host/etc/) | Offline copy of the drifted SRV01 configuration (practise before touching the VM) |
| [data/inventory.ini](data/inventory.ini) | Ansible inventory (no secrets) |
| [solution/remediate.yml](solution/remediate.yml) | Remediation playbook |
| [solution/exceptions.csv](solution/exceptions.csv) | Approved exception for LNX-04 |
| [solution/runbook-baseline-drift.md](solution/runbook-baseline-drift.md) | Runbook RBK-007 |

## 8. Implementation Steps

**Task 1 — Read the baseline as a traceability matrix (5.1.a, 5.1.b)**

Open `data/baseline-std003.json`. For each control, name the standard it implements and the policy above that
standard (for example CRY-01 → STD-002 → POL-004). Explain why the baseline has an id and version: auditors
need to know *which* baseline a host was measured against.

**Task 2 — Offline audit of the drifted copy**

```bash
python3 scripts/baseline_check.py data/baseline-std003.json --root data/sample-host
```

Explain LNX-01b: `sshd_config` says `PasswordAuthentication no`, yet the effective value is `yes`, because
Ubuntu's `sshd_config` includes `sshd_config.d/*.conf` at the top and OpenSSH uses the **first** value it reads.
The cloud image's `50-cloud-init.conf` wins.

**Task 3 — Live audit of SRV01**

Build SRV01 with the drift (copy the files of `data/sample-host/etc/` onto it, install
`nginx nftables auditd audispd-plugins`, `sudo nft -f /etc/nftables.conf`, restart services). Then copy the
script and baseline to SRV01 and run: `sudo python3 baseline_check.py baseline-std003.json --root / --evidence before.json`.
Also confirm the effective SSH setting the authoritative way: `sudo sshd -T | grep -Ei 'permitrootlogin|passwordauthentication'`.

**Task 4 — Functional tests before remediation (5.5.f)**

From ANALYST01:

```bash
ssh -o PubkeyAuthentication=no labadmin@10.0.105.30      # password prompt appears -> control NOT working
echo | openssl s_client -connect 10.0.105.30:443 -tls1_1 -cipher 'DEFAULT:@SECLEVEL=0' 2>&1 | grep -E 'Protocol *:|alert'
sudo nmap -sS -p 1-1024 10.0.105.30                      # what does a default-allow firewall expose?
```

Why `@SECLEVEL=0`? OpenSSL 3 *clients* refuse TLS 1.1 by default, so without it the test "passes" because of
the client, not the server — a functional test must isolate the control under test.

**Task 5 — Exception (5.1.e)**

LNX-04 cannot be met as written. Fill an exception: control, approver (CISO per POL-001), expiry date, reason,
compensating control. Compare with [solution/exceptions.csv](solution/exceptions.csv).

**Task 6 — Remediate through the runbook (5.1.c)**

Follow [solution/runbook-baseline-drift.md](solution/runbook-baseline-drift.md): ticket, dry run
(`ansible-playbook -i data/inventory.ini solution/remediate.yml --check --diff --ask-become-pass`), peer review,
apply. Note how the playbook fixes LNX-01 with `10-baseline.conf`, which sorts before `50-cloud-init.conf`, and
validates every file (`sshd -t`, `nginx -t`, `nft -c`) before replacing it.

**Task 7 — Re-test and collect evidence (5.5.a, 5.5.f)**

Repeat Task 4 (all must be refused now) and re-run the check with
`--exceptions exceptions.csv --evidence after.json`. Store `before.json` and `after.json` in the change ticket.
Verify integrity later with `sha256sum`.

## 9. Verification

| Check | Command | Expected after remediation |
|---|---|---|
| Baseline | `baseline_check.py ... --exceptions exceptions.csv` | `Score: 9/10 pass, 0 fail, 1 exception(s)`, exit 0 |
| SSH effective config | `sudo sshd -T \| grep -i passwordauthentication` | `passwordauthentication no` |
| Password login | `ssh -o PubkeyAuthentication=no labadmin@10.0.105.30` | `Permission denied (publickey)` |
| TLS 1.1 | `openssl s_client ... -tls1_1 -cipher 'DEFAULT:@SECLEVEL=0'` | `tlsv1 alert protocol version` |
| TLS 1.2/1.3 | `openssl s_client -connect 10.0.105.30:443` | `New, TLSv1.3, Cipher is ...` |
| Firewall | `sudo nft list chain inet filter input` | `policy drop;` |
| Time | `timedatectl show-timesync --property=ServerName` | `ServerName=10.0.105.5` |
| Evidence | `after.json` | Results, UTC timestamp, SHA-256 of each file read |

## 10. Expected Output

Real output on the drifted copy (run here):

```text
$ python3 scripts/baseline_check.py data/baseline-std003.json --root data/sample-host
Baseline BL-LNX-001 v1.1 (STD-003 Linux Server Security Baseline + STD-001 + STD-002) against root data/sample-host
  PASS      LNX-01a  SSH: root login disabled                     PermitRootLogin=no (from etc/ssh/sshd_config)
  FAIL      LNX-01b  SSH: password authentication disabled        PasswordAuthentication=yes (from etc/ssh/sshd_config.d/50-cloud-init.conf)
  FAIL      PWD-01   Local passwords at least 15 characters       minlen=8 (need ge 15)
  FAIL      PWD-02   No periodic forced password change           PASS_MAX_DAYS=90 (need ge 99999)
  FAIL      CRY-01   Web: TLS 1.0 and 1.1 not offered             /^\s*ssl_protocols[^;]*TLSv1(\.1)?(?![.\d])/ found in etc/nginx/nginx.conf
  FAIL      CRY-02   Web: only TLS 1.2/1.3 configured             /^\s*ssl_protocols(\s+TLSv1\.[23])+\s*;/ not found in etc/nginx/nginx.conf
  FAIL      LNX-02   Host firewall default-deny inbound           /chain input \{[^}]*policy drop/ not found in etc/nftables.conf
  PASS      LNX-03   Automatic security updates enabled           /^APT::Periodic::Unattended-Upgrade\s+"1";/ found in etc/apt/apt.conf.d/20auto-upgrades
  FAIL      LNX-04   Audit events forwarded (audisp syslog plugin /^\s*active\s*=\s*yes/ not found in etc/audit/plugins.d/syslog.conf
  FAIL      LNX-05   Time synchronised to internal NTP            /^NTP=10\.0\.105\.5\b/ not found in etc/systemd/timesyncd.conf
Score: 2/10 pass, 8 fail, 0 exception(s)
```

Real output on a copy remediated with the same changes as the playbook (run here):

```text
  PASS      LNX-01b  SSH: password authentication disabled        PasswordAuthentication=no (from etc/ssh/sshd_config.d/10-baseline.conf)
  ...
  EXCEPTION LNX-04   Audit events forwarded (audisp syslog plugin /^\s*active\s*=\s*yes/ not found in etc/audit/plugins.d/syslog.conf — approved by CISO until 2027-06-30
  PASS      LNX-05   Time synchronised to internal NTP            /^NTP=10\.0\.105\.5\b/ found in etc/systemd/timesyncd.conf
Score: 9/10 pass, 0 fail, 1 exception(s)
$ nft -c -f etc/nftables.conf && echo "nft check OK"
nft check OK
```

TLS functional test, run here against a local `openssl s_server` (OpenSSL 3.0.13) — first a server that still
allows TLS 1.1, then one with TLS 1.0/1.1 disabled:

```text
$ echo | openssl s_client -connect 127.0.0.1:8444 -tls1_1 -cipher 'DEFAULT:@SECLEVEL=0' | grep 'Protocol *:'
    Protocol  : TLSv1.1
$ echo | openssl s_client -connect 127.0.0.1:8443 -tls1_1 -cipher 'DEFAULT:@SECLEVEL=0'
...:error:0A00042E:SSL routines:ssl3_read_bytes:tlsv1 alert protocol version:...:SSL alert number 70
$ echo | openssl s_client -connect 127.0.0.1:8443 -tls1_1          # without SECLEVEL=0: the CLIENT refuses
...:error:0A0000BF:SSL routines:tls_setup_handshake:no protocols available:...
$ echo | openssl s_client -connect 127.0.0.1:8443 | grep ^New
New, TLSv1.3, Cipher is TLS_AES_256_GCM_SHA384
```

## 11. Troubleshooting Scenarios

| # | Injected fault | Symptom | Diagnosis | Root cause | Fix |
|---|---|---|---|---|---|
| 1 | Already present: `50-cloud-init.conf` | LNX-01b FAIL although `sshd_config` says `no` | `sudo sshd -T`, `ls /etc/ssh/sshd_config.d/` | OpenSSH first-match + Include at top | Drop-in `10-baseline.conf`; fix the image / cloud-init `ssh_pwauth: false` |
| 2 | Name the playbook's drop-in `90-baseline.conf` | Playbook succeeds, LNX-01b still FAIL | Same as above | `50-` sorts first and wins | Rename to `10-baseline.conf` |
| 3 | In `nftables.conf` write `policy drop` but forget `iif lo accept` | Local services (e.g. nginx → local app) break after reload | `sudo nft list ruleset`, `journalctl -u nginx` | Default deny also hits loopback | Add the loopback rule; test with `--check --diff` first |
| 4 | Exception expiry `2026-12-01` | LNX-04 shows FAIL again | `--exceptions` output | Exceptions are time-limited by design | Renew with CISO approval or implement the control |
| 5 | Functional TLS test without `@SECLEVEL=0` | "TLS 1.1 refused" even on the drifted server | Compare with the explicit cipher string | The client, not the server, refused | Isolate the control under test |
| 6 | `ssl_protocols` set in a `sites-enabled` server block too | Check PASS but scan shows TLS 1.1 | `sudo nginx -T \| grep ssl_protocols` | Baseline checked only `nginx.conf` | Check the effective config (`nginx -T`) or extend the baseline |

## 12. Final Solution

After the runbook, SRV01 passes nine controls and carries one approved, time-limited exception; functional tests
show password SSH, TLS 1.0/1.1 and non-allowed ports are refused; `before.json` and `after.json` with file hashes
are attached to the change. See [solution/remediate.yml](solution/remediate.yml),
[solution/exceptions.csv](solution/exceptions.csv) and
[solution/runbook-baseline-drift.md](solution/runbook-baseline-drift.md).

## 13. Lessons Learned

- Guidelines and benchmarks are tailored; standards are what you enforce; baselines are standards expressed so a
  machine can check them.
- Check the *effective* configuration (`sshd -T`, `nginx -T`), not the file you expect to matter.
- Exceptions are part of governance: approved by the right authority, time-limited, with compensating controls.
- A functional test must prove the control under test, not a side effect.
- Evidence with timestamps and hashes saves the next audit.

## 14. Cleanup and Reset

1. Revert SRV01 and ANALYST01 to their clean snapshots (or delete SRV01).
2. Delete `before.json`, `after.json` and any scan outputs; the supplied `data/sample-host` is never modified.
3. If you reused SRV01 for other labs, remove `/etc/ssh/sshd_config.d/10-baseline.conf` and restore the original
   `nftables.conf` only if you need the drifted state again.
