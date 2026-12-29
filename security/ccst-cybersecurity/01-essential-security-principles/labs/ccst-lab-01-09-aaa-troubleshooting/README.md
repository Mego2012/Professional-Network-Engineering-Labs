# Lab 01-09 — AAA Troubleshooting: Six Layered Faults Across RADIUS, MFA and Password Policy

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-01-09-aaa-troubleshooting` |
| Track / Module | Security — CCST Cybersecurity — [01 Essential Security Principles](../../README.md) |
| Level | 3 Advanced — multi-fault troubleshooting with a structured method and evidence |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3, EVE-NG, CML (R1) with Ubuntu VMs; VirtualBox/Hyper-V/VMware for the Linux nodes |
| Requirements | The Lab 01-06 environment (IOSv 15.9 or IOL-XE, AAA1, JUMP1, WS1) plus Lab 01-03's password policy and MFA on AAA1; `sshpass` (Ubuntu archive, free) on WS1 for the fault injector |
| Exam mapping | CCST Cybersecurity 100-160 — 1.3 |
| Validation status | Static review — scripts pass shellcheck; IOS and FreeRADIUS behaviour described from vendor documentation, output representative |

> **Ethics:** the "legacy sync job" that hammers an account with wrong passwords runs only against your lab server.
> The same activity against a real system is a password-guessing attack.

## 1. Objective

- Apply a **structured troubleshooting method** (define → gather → isolate → fix one thing → verify → document) to
  an AAA system where several faults hide behind each other.
- Use the right evidence for each AAA layer: `show aaa servers`, `debug radius`, `freeradius -X`, `tcpdump`,
  `radacct` detail files, `journalctl`, `faillock`, `timedatectl`.
- Diagnose and fix six faults: **wrong RADIUS ports**, **unknown RADIUS client**, **shared-secret mismatch**,
  **missing accounting**, **TOTP clock skew** and a **lockout loop** caused by a stale credential.
- Explain, for each fault, which AAA function (authentication, authorization, accounting) or which part of the
  password/MFA policy was affected, and what monitoring would have caught it earlier.

## 2. Scenario

Monday morning, three tickets arrive at once:

1. *Network team:* "We can't log in to R1 with our own accounts. Only the break-glass account works, and it's slow."
2. *Auditor:* "R1's management sessions since Friday have no accounting records."
3. *Server team:* "carol is locked out of AAA1 every few minutes even after we unlock her, and the jump host keeps
   rejecting our MFA codes."

Nobody admits to a change. Your task: restore service, prove each fix with evidence, and write a short post-incident
note with the root causes and the monitoring that would have caught each one.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | RADIUS client router (broken config) | IOSv 15.9 / IOL-XE | 1 |
| AAA1 | FreeRADIUS server, SSH target with password policy + TOTP (Lab 01-03) | Ubuntu Server 24.04 | 1 |
| JUMP1 | MFA jump host (Lab 01-06) | Ubuntu Server 24.04 | 1 |
| WS1 | Administrator workstation (runs the hidden "legacy sync" timer) | Ubuntu Desktop 24.04 / Kali | 1 |
| SW-USERS, SW-MGMT | Segments | Unmanaged switches | 2 |

If you skipped Labs 01-03 and 01-06, build them first: this lab breaks a working system.

## 4. Topology

```mermaid
flowchart LR
    WS1["WS1 10.10.10.21<br/>(timer: lab-legacy-sync)"] --- SWU(["SW-USERS 10.10.10.0/24"])
    SWU -- "Gi0/0 10.10.10.1" --- R1["R1<br/>RADIUS client"]
    R1 -- "Gi0/1 10.10.99.1" --- SWM(["SW-MGMT 10.10.99.0/24"])
    SWM --- AAA1["AAA1 10.10.99.10<br/>FreeRADIUS 1812/1813<br/>sshd + faillock + TOTP"]
    SWM --- JUMP1["JUMP1 10.10.99.20<br/>key + RADIUS + TOTP"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi0/0 / Gi0/1 | 10.10.10.1/24 / 10.10.99.1/24 | Users / management (RADIUS source) |
| AAA1 | eth0 | 10.10.99.10/24 | RADIUS, SSH |
| JUMP1 | eth0 | 10.10.99.20/24 | Jump host |
| WS1 | eth0 | 10.10.10.21/24 | Admin workstation |

The lab's ACLs from Lab 01-06 are unchanged; for this lab temporarily permit WS1 → AAA1 SSH (the "legacy sync"
job needs it): on R1 add `15 permit tcp host 10.10.10.21 host 10.10.99.10 eq 22` to `USERS-TO-MGMT`.

## 6. VLAN Table

Not applicable — routed segments on unmanaged switches, as in Lab 01-06.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/broken/R1.cfg](configs/broken/R1.cfg) | R1 as found on Monday (contains faults) |
| [configs/final/R1.cfg](configs/final/R1.cfg) | Known-good R1 (same as Lab 01-06 final) — open only after you finish |
| [scripts/inject-faults.sh](scripts/inject-faults.sh) | Instructor/partner script: injects the AAA1, JUMP1 and WS1 faults |
| [scripts/aaa-healthcheck.sh](scripts/aaa-healthcheck.sh) | Read-only health check for AAA1: service, config parse, ports, firewall, client entry, accounting freshness, NTP, faillock |

## 8. Implementation Steps

### Task 1 — Set the stage (instructor or partner)

1. Snapshot all VMs as `pre-faults`.
2. R1: paste [configs/broken/R1.cfg](configs/broken/R1.cfg) (re-enter the real RADIUS key where the placeholder is).
3. `sudo ./inject-faults.sh aaa1` on AAA1, `sudo ./inject-faults.sh jump1` on JUMP1, `sudo ./inject-faults.sh ws1` on WS1.
4. Hand over the three tickets — not the script.

### Task 2 — Define the problem and gather a baseline

Write a problem statement per ticket (who, what, since when, what still works). Then gather evidence **before**
changing anything:

```text
R1#  show aaa servers
R1#  show running-config | section radius|aaa|line vty
R1#  show logging | include RADIUS|AAA|SEC_LOGIN
AAA1$ sudo ./aaa-healthcheck.sh 10.10.99.1 carol
AAA1$ sudo tcpdump -ni eth0 udp port 1812 or udp port 1813 or udp port 1645 or udp port 1646 or icmp
JUMP1$ timedatectl; journalctl -u ssh --since "-15 min" | tail
```

### Task 3 — Isolate layer by layer (one change at a time)

Work through the RADIUS path bottom-up — packet leaves R1 → arrives at AAA1 → accepted as a client → decrypted →
answered → accounted. After **each** fix, repeat the same test (`ssh neteng1@10.10.99.1` from JUMP1) and note what
changed in the evidence. The faults are layered: fixing one reveals the next.

| Step | Question | Evidence to use |
|---|---|---|
| 1 | Do RADIUS packets reach AAA1 on the right port? | `tcpdump` on AAA1 (ports, ICMP port unreachable), `show aaa servers` |
| 2 | Does FreeRADIUS accept the packet as from a known client? | `freeradius -X` (stop the service first) |
| 3 | Can the server read the password? | `freeradius -X` warnings, `debug radius authentication` on R1 |
| 4 | Are sessions accounted? | `show aaa servers` Account counters, `radacct/10.10.99.1/detail-*`, `show run \| section line vty` |
| 5 | Why is TOTP rejected? | `journalctl -u ssh`, `timedatectl` on JUMP1 vs WS1, `oathtool` codes |
| 6 | Why does carol keep locking? | `faillock --user carol`, `/var/log/auth.log` source IPs, then the source host's timers |

### Task 4 — Fix and verify each fault

Use the answer key in section 11 only after you have written your own root cause for a fault.

### Task 5 — Post-incident note

For each of the six faults: symptom, evidence, root cause, fix, AAA function affected, and **one monitoring rule**
that would have caught it (e.g. "alert when `show aaa servers` reports the server DEAD", "alert when no accounting
Start arrives from a NAS for 24 h", "alert on ≥3 lockouts per account per hour").

## 9. Verification

| Check | Command | Expected after all fixes |
|---|---|---|
| RADIUS reachability | `show aaa servers` | `State: current UP`, auth timeouts stop increasing |
| Authentication | `ssh neteng1@10.10.99.1` from JUMP1 | Prompt `R1#` immediately (no 9-second fallback delay) |
| Authorization | `show privilege` as helpdesk1 | `Current privilege level is 1` |
| Accounting | `sudo ./aaa-healthcheck.sh` | Latest detail file modified seconds ago; Start records increase |
| Time | `timedatectl` on JUMP1 | `System clock synchronized: yes` |
| MFA | `ssh neteng1@10.10.99.20` from WS1 | Code accepted on first try |
| Lockout | `sudo faillock --user carol` 10 minutes after the fix | No new failure records |
| Health check | `sudo ./aaa-healthcheck.sh 10.10.99.1 carol` | Every line `PASS` or `INFO` |

### Success criteria (measurable)

- [ ] All 6 faults found and fixed; for each, at least one piece of evidence **before** and **after** the fix.
- [ ] Fixes made in the order they were revealed, one change at a time (your notes show the test repeated each time).
- [ ] `aaa-healthcheck.sh` shows 0 `FAIL` lines.
- [ ] 0 failed SSH logins for carol in `/var/log/auth.log` in the 10 minutes after the final fix.
- [ ] Post-incident note lists 6 root causes with one monitoring rule each.

## 10. Expected Output

Representative output; values differ.

Before any fix (ports wrong):

```text
R1# show aaa servers
RADIUS: id 1, priority 1, host 10.10.99.10, auth-port 1645, acct-port 1646, hostname AAA1
     State: current DEAD, duration 41s, previous duration 0s
     Dead: total time 41s, count 1
     Authen: request 3, timeouts 3, failover 0, retransmission 2
             Response: accept 0, reject 0, challenge 0

AAA1$ sudo tcpdump -ni eth0 udp port 1645 or icmp
10:02:11.402 IP 10.10.99.1.1645 > 10.10.99.10.1645: RADIUS, Access-Request (1), id: 0x0c length: 81
10:02:11.402 IP 10.10.99.10 > 10.10.99.1: ICMP 10.10.99.10 udp port 1645 unreachable, length 117
```

After fixing the ports (unknown client):

```text
Ignoring request to auth address * port 1812 bound to server default from unknown client 10.10.99.1 port 1645 proto udp
```

After fixing the client address (secret mismatch):

```text
(0) pap: WARNING: Unprintable characters in the password. Double-check the shared secret on the server and the NAS!
(0) pap: ERROR: PAP password check failed
```

Health check with remaining faults:

```text
PASS  freeradius service running
PASS  freeradius configuration parses (freeradius -XC)
PASS  listening on UDP 1812
PASS  listening on UDP 1813
PASS  RADIUS client 10.10.99.1 defined in clients.conf
INFO  latest accounting file /var/log/freeradius/radacct/10.10.99.1/detail-20261226 modified 259200 s ago
INFO  Start records in that file: 4
PASS  clock NTP-synchronised
INFO  faillock.conf: deny = 3
INFO  faillock.conf: unlock_time = 0
INFO  carol: 3 valid failure records in faillock
INFO  failed SSH logins for carol: 57 from 10.10.10.21
```

## 11. Troubleshooting Scenarios

The six injected faults are the troubleshooting scenarios of this lab. Try each before opening the key.

| # | Where | Symptom you see |
|---|---|---|
| F1 | R1 | RADIUS users fail, break-glass works after ~9 s, server marked DEAD |
| F2 | AAA1 | Same symptom as F1 after F1 is fixed; now packets arrive at 1812 |
| F3 | AAA1 | Same symptom again; FreeRADIUS now processes the packet |
| F4 | R1 | Logins work; no new accounting records |
| F5 | JUMP1 | Key and password accepted; every TOTP code rejected |
| F6 | AAA1 + WS1 | carol locked out; unlocking helps for about a minute |

<details><summary>Answer key</summary>

**F1 — legacy RADIUS ports.** `radius server AAA1` uses `auth-port 1645 acct-port 1646` (the old, pre-RFC 2865
ports). AAA1 listens on 1812/1813, so the kernel answers with ICMP port unreachable and R1 times out, marks the
server dead and falls back to `local`. Fix: `address ipv4 10.10.99.10 auth-port 1812 acct-port 1813`. Function hit:
authentication (and accounting).

**F2 — unknown client.** In `clients.conf` the `r1-mgmt` block has `ipaddr = 10.10.99.11`. FreeRADIUS silently
ignores packets from unknown sources (by design: it must not help attackers probe for secrets). Fix: `10.10.99.1`,
restart FreeRADIUS. Monitoring: the "unknown client" log line.

**F3 — shared secret drift.** Someone "rotated" the secret on the server only (it now ends in `-rotated`). The
password arrives garbled → PAP fails → Access-Reject, and R1 discards the reply because its authenticator does not
validate with R1's secret. Fix: same new secret on both sides, changed in one maintenance window. Lesson: secret
rotation is a two-sided change.

**F4 — accounting not applied to the VTY lines.** `aaa accounting exec VTY-ACCT start-stop group RAD-ADMINS` exists
globally, but the line command `accounting exec VTY-ACCT` is missing under `line vty 0 4`. A named method list does
nothing until it is applied. `show aaa servers` shows `Account: request 0`. Fix: add the line command. Function hit:
accounting — the auditor's ticket.

**F5 — TOTP clock skew.** JUMP1's NTP was disabled and its clock moved 4 minutes ahead; with a window of ±1 step
(30 s) no code from the phone/`oathtool` can match. `journalctl -u ssh` shows `Invalid verification code`. Fix:
`sudo timedatectl set-ntp true` (check `timedatectl timesync-status`). Lesson: time is a dependency of MFA and of every
log timeline.

**F6 — lockout loop.** `/var/log/auth.log` on AAA1 shows a failed password for carol every 60 s from 10.10.10.21.
On WS1, `systemctl list-timers` reveals `lab-legacy-sync.timer` running a script with an old credential. Combined
with `deny = 3` and `unlock_time = 0` (never auto-unlock), every unlock is undone within a minute — a self-inflicted
denial of service. Fix: disable and remove the timer (`sudo systemctl disable --now lab-legacy-sync.timer`), restore
the policy (`deny = 5`, `unlock_time = 900` as in Lab 01-03), then `sudo faillock --user carol --reset`. Lesson:
lockout policies protect against guessing but can be turned into a DoS; service accounts must not share human
credentials, and a lockout alert must include the source address.

</details>

## 12. Final Solution

R1 again matches [configs/final/R1.cfg](configs/final/R1.cfg): RADIUS on 1812/1813 and accounting applied to the VTY
lines. AAA1's client entry for R1 has the right address and the same secret as R1, the faillock policy is back to
`deny = 5` / `unlock_time = 900`, and carol is unlocked. JUMP1 is NTP-synchronised. The legacy timer on WS1 is
removed. `aaa-healthcheck.sh` reports no failures, and the post-incident note lists six root causes and six
monitoring rules.

## 13. Lessons Learned

- Identical symptoms ("RADIUS users fail, break-glass works") can have three different causes stacked on each other;
  only evidence at each layer separates them.
- Change one thing, retest, record — otherwise you cannot tell which change fixed what.
- FreeRADIUS `-X` and IOS `debug radius` are the two halves of the same conversation; read both.
- Defining a method list is not applying it (F4) — the same trap exists for ACLs, policies and GPOs.
- Security controls have dependencies (time for TOTP, consistent secrets for RADIUS) and failure modes (lockout as
  DoS) that must be monitored.

## 14. Cleanup and Reset

1. Revert all VMs to the `pre-faults` snapshot, or keep your fixed state.
2. WS1: if not reverted, `sudo systemctl disable --now lab-legacy-sync.timer`, delete
   `/etc/systemd/system/lab-legacy-sync.*` and `/usr/local/bin/lab-legacy-sync.sh`, `sudo systemctl daemon-reload`.
3. AAA1: if not reverted, `sudo cp /etc/freeradius/3.0/clients.conf.pre-faults /etc/freeradius/3.0/clients.conf`.
4. R1: remove the temporary ACL line `no 15` under `ip access-list extended USERS-TO-MGMT`.
5. Continue with Lab 01-10, or tear down the topology as described in Lab 01-06, section 14.
