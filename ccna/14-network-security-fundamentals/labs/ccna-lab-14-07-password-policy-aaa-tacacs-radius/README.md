# Lab 14-07 — Password Policy Enforcement, TACACS+ vs RADIUS AAA and a Security Program Access Audit

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-14-07-password-policy-aaa-tacacs-radius` |
| Track / Module | CCNA — [14 Network Security Fundamentals](../../README.md) |
| Level | 3 Advanced — audit, enforce and evidence; two AAA protocols side by side; failure handling |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 + IOSvL2 15.2 (CML reference images; CML-Free uses IOL-XE/IOL-L2), Ubuntu/Debian with tac_plus, FreeRADIUS 3.x and tcpdump, Alpine/Ubuntu admin host with OpenSSH (free); 4 nodes, fits CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 5.2, 5.4, 5.8 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Audit an inherited configuration and classify every stored credential by **type** (0, 5, 7, 8, 9); replace them
  with scrypt (type 9) hashes and enforce **password complexity**, **minimum length**, **lockout** and **login blocking**.
- Use a **password alternative**: SSH public-key authentication for an automation account, and design MFA,
  certificate and biometric options for administrators with measurable criteria.
- Implement **TACACS+** on R1 (per-command authorization and command accounting) and **RADIUS** on SW1 (privilege
  level and exec accounting), then compare **authentication, authorization and accounting** on evidence: packet
  captures, accounting records and what each protocol can and cannot control.
- Handle failure: local break-glass fallback, a console that never depends on the network, and the command-authorization
  lock-out trap.
- Run a **security program access audit**: compare accounting records and accounts with the training roster and
  leaver list, find the gaps in the training and physical-access elements, remediate and re-verify.

## 2. Scenario

You inherit the management network of a 300-person company after the previous engineer left. Internal audit has asked
for three things before the next external audit:

| # | Requirement |
|---|---|
| P1 | No reversible or weakly hashed credential anywhere; local passwords ≥ 14 characters with complexity; brute force is blocked without locking out the jump host |
| P2 | Administrators authenticate centrally; help-desk staff can troubleshoot but cannot view or change configuration; every command is recorded |
| P3 | Automation logs in without a password; an MFA design for human administrators is approved |
| P4 | A local break-glass account works only when the AAA server is down; the console never needs the AAA server |
| P5 | An access review proves that only trained, current staff hold access, and that every console (physical) login is accounted for |

R1 is migrated to TACACS+. SW1 uses RADIUS for now, so you can compare both protocols with the same users.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1 | Router-on-a-stick for MGMT/SERVERS, TACACS+ client | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| SW1 | Access switch, RADIUS client | Cisco IOSvL2 15.2 (CML-Free: IOL-L2) | 1 |
| SRV-AAA | TACACS+ (tac_plus) and RADIUS (FreeRADIUS 3.x) server | Ubuntu 20.04/22.04 or Debian 11 | 1 |
| PC-ADMIN | Jump host: SSH client and key pair | Alpine or Ubuntu with `openssh-client` | 1 |

> **Requirements and licensing:** IOSv/IOSvL2 are Cisco CML reference platform images (CML Personal/Enterprise;
> GNS3/EVE-NG need legally obtained copies); CML-Free substitutes IOL-XE/IOL-L2 and the 4 nodes fit its limit.
> **tac_plus:** the Shrubbery daemon is packaged as `tacacs+` (service `tacacs_plus`, config
> `/etc/tacacs+/tac_plus.conf`) on Debian 11 and Ubuntu 20.04/22.04; if your release no longer ships it, build
> `tac_plus-ng` from the Event-Driven Servers project (different configuration syntax) or use Cisco ISE (90-day
> evaluation). FreeRADIUS 3.x, OpenSSH and tcpdump are free. **Common Criteria password policy**
> (`aaa common-criteria policy`) is available on recent IOS 15.x and IOS XE releases; if `?` does not list it on your
> image, do that step on IOL-XE or Catalyst 8000v and record the result. Packet Tracer supports TACACS+/RADIUS logins
> but not command authorization, common-criteria or public-key SSH — use the emulator.

## 4. Topology

```mermaid
flowchart TB
    R1["R1<br/>Gi0/0.99 10.0.99.1/24 (TACACS+ source)<br/>Gi0/0.100 10.0.100.1/24"] == "Gi0/0 — trunk 99,100 native 999 — Gi0/0" === SW1["SW1<br/>Vlan99 10.0.99.2/24 (RADIUS source)"]
    SW1 -- "Gi0/1 VLAN 99" --- ADM["PC-ADMIN<br/>10.0.99.10/24<br/>jump host"]
    SW1 -- "Gi0/2 VLAN 100" --- AAA["SRV-AAA 10.0.100.20/24<br/>tac_plus TCP 49<br/>FreeRADIUS UDP 1812/1813"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| R1 | Gi0/0.99 | 10.0.99.1/24 | — | MGMT, TACACS+ source |
| R1 | Gi0/0.100 | 10.0.100.1/24 | — | SERVERS gateway |
| SW1 | Vlan99 | 10.0.99.2/24 | 10.0.99.1 | Management, RADIUS source |
| SRV-AAA | eth0 | 10.0.100.20/24 | 10.0.100.1 | tac_plus + FreeRADIUS |
| PC-ADMIN | eth0 | 10.0.99.10/24 | 10.0.99.1 | Jump host, exempt from quiet mode |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | SW1 ports |
|---|---|---|---|---|
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | Gi0/1, SVI, trunk |
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 | Gi0/2, trunk |
| 666 | BLACKHOLE | — | — | Gi0/3 (shutdown) |
| 999 | NATIVE-UNUSED | — | — | Native VLAN on Gi0/0 |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg) | As-found R1 with the password weaknesses to audit (Task 1) |
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 final: password policy, TACACS+, command authorization/accounting |
| [configs/final/SW1.cfg](configs/final/SW1.cfg) | SW1 final: password policy, RADIUS AAA |
| [scripts/tac_plus.conf](scripts/tac_plus.conf) | tac_plus groups `netops`, `helpdesk`, `automation` and users |
| [scripts/freeradius-snippets.conf](scripts/freeradius-snippets.conf) | FreeRADIUS client SW1 and users `alice`, `bob` |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Audit the inherited credentials (deliverable D1).** Load [configs/initial/R1.cfg](configs/initial/R1.cfg)
and the VLAN/trunk part of SW1. On R1 run `show running-config | include password|secret|username|transport`.
For every line fill in:

| Line | Storage type | How it is stored | How fast an attacker recovers it | Finding |
|---|---|---|---|---|
| `enable password …` | 0 | Clear text | Immediately | Use `enable algorithm-type scrypt secret` |
| `username admin … password 0 …` | 0 | Clear text | Immediately | Shared account, clear text |
| `username backup … password 7 …` | 7 | Reversible Vigenère-style obfuscation | Seconds with public tools | Not a hash |
| `username contractor1 … secret 5 …` | 5 | Salted MD5 | Offline cracking, fast on GPUs | Weak hash; leaver account? |
| `line vty … password …` / `transport input telnet ssh` | 0 | Clear text, sent over Telnet | Sniffed on the wire | No individual accountability |

Also note: `exec-timeout 0 0` on the console, no `aaa new-model`, no minimum length, no login blocking. The target
types are **8** (PBKDF2-SHA-256) or **9** (scrypt); this lab uses 9. `service password-encryption` only turns type 0
into type 7 — it hides passwords from shoulder-surfing, it is not protection.

**Task 2 — Local password storage and policy (R1 and SW1).** Remove the weak lines (`no enable password`,
`no username admin`, `no username backup`, `no username contractor1`) and apply:

```text
security passwords min-length 14
enable algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
aaa new-model
aaa common-criteria policy PW-POLICY
 min-length 14
 max-length 64
 upper-case 1
 lower-case 1
 numeric-count 1
 special-case 1
 char-changes 4
username breakglass common-criteria-policy PW-POLICY privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
aaa local authentication attempts max-fail 5
```

Replace `CHANGE_ME_LAB_ONLY` with your own lab passwords that satisfy the policy. Then test the policy: try
`username test1 common-criteria-policy PW-POLICY privilege 1 algorithm-type scrypt secret Password1` — it must be
rejected (no special character, shorter than 14). `security passwords min-length` applies to all local secrets;
the Common Criteria policy adds complexity rules for the users it is attached to. `char-changes 4` requires at least
four changed characters when a password is changed. If your image does not accept `common-criteria-policy` in this
position, type `username breakglass ?` and follow the order the help shows.

**Task 3 — Brute-force protection without locking yourself out.**

```text
ip access-list standard QUIET-EXEMPT
 10 permit host 10.0.99.10
login block-for 300 attempts 5 within 60
login quiet-mode access-class QUIET-EXEMPT
login delay 2
login on-failure log
login on-success log
```

From SW1 (any host except PC-ADMIN), run `ssh -l nobody 10.0.99.1` five times with a wrong password. R1 enters
**quiet mode** for 300 s: further connections are refused, except from 10.0.99.10 (the jump host). Check with
`show login` and `show login failures`. Separately, five wrong passwords for `breakglass` over SSH increment
`aaa local authentication attempts`; check `show aaa local user lockout`. Cisco documents that privilege-15 users
are exempt from this local lockout — test it on your image and record the result; it affects how you protect the
break-glass account.

**Task 4 — Build SRV-AAA.**

```bash
sudo apt-get update && sudo apt-get install -y tacacs+ freeradius freeradius-utils tcpdump
sudo ip addr add 10.0.100.20/24 dev eth0 && sudo ip route add default via 10.0.100.1
sudo cp /etc/tacacs+/tac_plus.conf /etc/tacacs+/tac_plus.conf.orig
sudo cp tac_plus.conf /etc/tacacs+/tac_plus.conf     # from scripts/, after replacing the placeholders
sudo systemctl restart tacacs_plus
```

Append the client and users from [scripts/freeradius-snippets.conf](scripts/freeradius-snippets.conf) to
`/etc/freeradius/3.0/clients.conf` and `/etc/freeradius/3.0/mods-config/files/authorize` (back up both first),
then `sudo systemctl restart freeradius` and test locally with
`radtest alice '<password>' 127.0.0.1 0 testing123`. Replace every placeholder before starting the services and
use `sudo chmod 600` on both files: they hold the shared secrets.

**Task 5 — TACACS+ on R1: console first, then VTY.**

```text
aaa authentication login CONSOLE local
line con 0
 login authentication CONSOLE
tacacs server TAC1
 address ipv4 10.0.100.20
 key CHANGE_ME_LAB_ONLY
 timeout 5
aaa group server tacacs+ TAC-LAB
 server name TAC1
 ip tacacs source-interface GigabitEthernet0/0.99
aaa authentication login VTY-AUTH group TAC-LAB local
aaa authorization exec VTY-AUTH group TAC-LAB local
aaa accounting exec default start-stop group TAC-LAB
```

Keep one SSH session open, open a second as `alice` and confirm level 15. **Only then** add command authorization
and accounting:

```text
aaa authorization commands 1 VTY-AUTH group TAC-LAB local
aaa authorization commands 15 VTY-AUTH group TAC-LAB local
aaa authorization config-commands
aaa accounting commands 1 default start-stop group TAC-LAB
aaa accounting commands 15 default start-stop group TAC-LAB
line vty 0 4
 authorization commands 1 VTY-AUTH
 authorization commands 15 VTY-AUTH
```

Commands are authorized **by the privilege level they belong to**: `show ip interface brief` is a level-1 command,
`show running-config` and `configure terminal` are level 15, so both levels need a list. The console is not
authorized for commands because `aaa authorization console` is not configured — on purpose (P4).

Log in as `bob` and try `show ip interface brief`, `clear counters`, `show running-config`, `configure terminal`.
The first two are permitted by the `helpdesk` group, the last two are denied with `Command authorization failed.`

**Task 6 — RADIUS on SW1 with the same users.** Apply the AAA part of [SW1.cfg](configs/final/SW1.cfg). Log in as
`bob`: he lands at privilege 1 (`Cisco-AVPair = "shell:priv-lvl=1"`). Try to give him `clear counters` but not
`show running-config` using RADIUS alone — you cannot: RADIUS returns one authorization result at login and IOS has
no per-command RADIUS authorization. Record this in D3.

**Task 7 — Password alternative: SSH public key for automation.** On PC-ADMIN:

```bash
ssh-keygen -t rsa -b 2048 -f ~/.ssh/r1_automation -C automation
ssh-keygen -l -E md5 -f ~/.ssh/r1_automation.pub   # MD5:8f:b4:... -> remove colons, upper-case
```

On R1 (your hash, not the example):

```text
ip ssh pubkey-chain
 username automation
  key-hash ssh-rsa 8FB4F858DD7E5AFB372780EC653DB371
```

Connect with `ssh -i ~/.ssh/r1_automation -o PubkeyAcceptedAlgorithms=+ssh-rsa -o HostKeyAlgorithms=+ssh-rsa
automation@10.0.99.1` (recent OpenSSH clients disable the SHA-1 `ssh-rsa` signature that IOS 15.x uses). The key
authenticates the user locally; **authorization and accounting still come from TACACS+** (group `automation` may only
run `show` commands). Try `configure terminal` as `automation` — denied.

**Task 8 — Design MFA, certificates and biometrics (deliverable D2).** Write a one-page design for human
administrators that meets these criteria: (a) two independent factors for every VTY login; (b) the break-glass path
still works when the MFA service is down; (c) no shared accounts; (d) one sentence on where certificates and biometrics
fit. Expected elements: TACACS+/RADIUS server that validates password + TOTP/push (for example ISE or a RADIUS proxy
to an MFA provider) — the router itself is unchanged, only the server and the user's token change; break-glass is local
and stored in a sealed vault with use monitored (Task 10); certificates suit machine identity (EAP-TLS for 802.1X, SSH
certificates or X.509 for automation); biometrics unlock the administrator's workstation or token, they are not sent to
the network device.

**Task 9 — Compare AAA on evidence (deliverable D3).** On SRV-AAA run
`sudo tcpdump -ni eth0 -A 'tcp port 49 or udp port 1812 or udp port 1813'` while `alice` logs in to R1 and then to SW1.
Fill this matrix from what you **observed**:

| Question | TACACS+ (R1) | RADIUS (SW1) | Evidence |
|---|---|---|---|
| Transport and port | | | tcpdump |
| Is the user name readable in the capture? | | | tcpdump `-A` output |
| Are authentication and authorization separate exchanges? | | | `debug tacacs` / `debug radius` |
| Can single commands be authorized? | | | Task 5 vs Task 6 |
| What does accounting record? | | | `/var/log/tac_plus.acct` vs `/var/log/freeradius/radacct/10.0.99.2/detail-*` |
| Typical use | | | — |

**Task 10 — Failure handling.** Stop tac_plus (`sudo systemctl stop tacacs_plus`). From PC-ADMIN log in to R1 as
`alice` (fails) and as `breakglass` (succeeds after the timeout, because the server does not answer). Note that command
authorization also falls back to `local`, so `breakglass` can still configure. Console login works without delay.
Start tac_plus again.

**Task 11 — Security program access audit (deliverable D4).** Add the as-found accounts the previous engineer left on
SRV-AAA by appending to `tac_plus.conf` and restarting the service:

```text
user = carol {
    member = netops
    login = cleartext CHANGE_ME_LAB_ONLY
}
user = dave {
    member = netops
    login = cleartext CHANGE_ME_LAB_ONLY
}
```

Generate activity: log in to R1 as `carol` and run `show running-config`; log in as `dave` and run
`configure terminal` / `exit`; log in once at the **console** as `breakglass` and run `show clock`. Then audit using
only evidence (`/var/log/tac_plus.acct`, R1 `show logging`, `show running-config | include banner|username`) against
the HR and training roster:

| User | Role | Training completed | HR status |
|---|---|---|---|
| alice | Network engineer | CCNA-level course, 2026-03 | Active |
| bob | Help desk | Help-desk course, 2026-09 | Active |
| carol | Help desk | None yet (scheduled 2027-01) | Joined 2026-12-01 |
| dave | Contractor | Network course, 2025-05 | Left 2026-11-30 |

Your D4 must contain at least these findings, each with evidence and an owner:

1. **Training element:** `carol` holds full `netops` access before any training (accounting shows `show running-config`).
2. **Leaver process:** `dave` still authenticates after his leaving date.
3. **Physical access element:** a console login by `breakglass` appears in the exec accounting with port `tty0`
   (console); it needs a matching closet badge entry and a ticket, or it is an incident.
4. **User awareness element:** every device shows the login banner that tells administrators commands are recorded
   (check R1 and SW1).

Remediate: delete `dave`, move `carol` to the `helpdesk` group only after training (until then remove her), restart
tac_plus, and prove it: `dave` and `carol` logins are rejected, `bob` still works.

## 9. Verification

| # | Command / check | Expected | Proves |
|---|---|---|---|
| 1 | R1/SW1 `show running-config \| include password\|secret` | Only `secret 9` lines (and `key 7` for server keys after `service password-encryption`) | P1 storage |
| 2 | R1 `show aaa common-criteria policy name PW-POLICY` | min 14, max 64, one of each class, 4 char changes | P1 complexity |
| 3 | Weak password for a policy user (Task 2) | Rejected | P1 enforcement |
| 4 | R1 `show login` after five failures from SW1 | `Router presently in Quiet-Mode`, exempt ACL QUIET-EXEMPT; PC-ADMIN can still SSH | P1 brute force, no self lock-out |
| 5 | R1 `show aaa servers` / `show tacacs` | TAC1 UP, packets sent = received | TACACS+ reachability |
| 6 | `bob` on R1: `show running-config` | `Command authorization failed.` | P2 per-command authorization |
| 7 | SRV-AAA `tail /var/log/tac_plus.acct` | One line per command with user, port, `cmd=` | P2 command accounting |
| 8 | `bob` on SW1: `show privilege` | Level 1 | RADIUS authorization at login only |
| 9 | `ssh -i … automation@10.0.99.1`, `show users` | Login without password; `configure terminal` denied | P3 key-based alternative |
| 10 | tac_plus stopped: `breakglass` VTY login; console login | Both succeed (VTY after timeout) | P4 |
| 11 | tcpdump on SRV-AAA | RADIUS shows `User-Name` in clear; TACACS+ body unreadable | D3 |
| 12 | After remediation: `dave`/`carol` logins | Rejected; accounting shows no new records for them | P5 |

## 10. Expected Output

Representative output; counters, times and hashes will differ.

```text
R1# show login
     A login delay of 2 seconds is applied.
     Quiet-Mode access list QUIET-EXEMPT is applied.
     All successful login is logged.
     All failed login is logged.

     Router enabled to watch for login Attacks.
     If more than 5 login failures occur in 60 seconds or less,
     logins will be disabled for 300 seconds.

     Router presently in Quiet-Mode.
     Will remain in Quiet-Mode for 271 seconds.
     Restricted logins filtered by applied ACL QUIET-EXEMPT.
```

```text
R1# show aaa common-criteria policy name PW-POLICY
Policy name: PW-POLICY
Minimum length: 14
Maximum length: 64
Upper Count: 1
Lower Count: 1
Numeric Count: 1
Special Count: 1
Number of character changes 4
Valid forever. User tied to this policy will not expire.
```

```text
R1# show running-config
Command authorization failed.
```

```text
SRV-AAA$ sudo tail -n 4 /var/log/tac_plus.acct
Dec 15 10:20:11  10.0.99.1  bob         tty2  10.0.99.10  start  task_id=21  timezone=UTC  service=shell
Dec 15 10:20:19  10.0.99.1  bob         tty2  10.0.99.10  stop   task_id=22  timezone=UTC  service=shell  priv-lvl=15  cmd=clear counters <cr>
Dec 15 10:31:02  10.0.99.1  breakglass  tty0  async       start  task_id=30  timezone=UTC  service=shell
Dec 15 10:31:09  10.0.99.1  breakglass  tty0  async       stop   task_id=31  timezone=UTC  service=shell  priv-lvl=15  cmd=show clock <cr>
```

(The file is tab-separated; spacing here is for readability. `tty0` is the console line.)

**D3 reference:** TACACS+ — TCP 49, whole body encrypted, authentication/authorization/accounting are separate
exchanges, per-command authorization and command accounting, typical for device administration. RADIUS — UDP 1812/1813,
only the User-Password attribute is hidden (user name and other attributes are readable), authentication and
authorization are combined in Access-Accept, no per-command authorization, typical for network access (802.1X, VPN,
Wi-Fi).

## 11. Troubleshooting Scenarios

**Fault A — Help desk can read the configuration**

- *Break it:* in `tac_plus.conf` move `permit .*` above the two `deny` lines in `cmd = show`, restart tac_plus.
- *Symptoms:* `bob` runs `show running-config` successfully; the accounting log records it.
- *Diagnose:* `debug aaa authorization` on R1 shows `PASS_ADD` for `cmd=show cmd-arg=running-config`; read the cmd block order.
- *Root cause:* tac_plus evaluates `permit`/`deny` lines top-down; the first match wins.
- *Fix:* put specific denies first; verify again as `bob`.

**Fault B — Locked out of configuration mode everywhere**

- *Break it:* `aaa authorization commands 15 default group TAC-LAB` (no `local`), `aaa authorization console`, then stop tac_plus.
- *Symptoms:* every level-15 command fails with `Command authorization failed.`, also on the console and for `breakglass`.
- *Diagnose:* `show running-config | include authorization` (if you still can); `show tacacs` shows failed connects.
- *Fix:* start tac_plus again and correct the list (add `local`, remove `aaa authorization console`). On real equipment
  without the server this needs a password-recovery reload — the reason the lab configures the console method list first.

**Fault C — TACACS+ key mismatch**

- *Break it:* change `key` under `tacacs server TAC1` on R1.
- *Symptoms:* `alice` and `bob` cannot log in; after the timeout `breakglass` succeeds because IOS treats the failed
  exchange as an error and moves to `local`. Compare with RADIUS, where a wrong key makes the password undecodable and the
  server **rejects** the login (Lab 14-02 Fault B).
- *Diagnose:* `debug tacacs` on R1 and `sudo tac_plus -C /etc/tacacs+/tac_plus.conf -G -d 16` (foreground, debug) on SRV-AAA,
  which reports a decryption or packet error from 10.0.99.1.
- *Fix:* identical key on both sides.

**Fault D — A weak password is accepted**

- *Break it:* create `username tester privilege 1 algorithm-type scrypt secret abcdefghijklmnop` (16 lower-case
  letters) **without** `common-criteria-policy`.
- *Symptoms:* the line is accepted — it satisfies `security passwords min-length 14`, which checks length only.
- *Diagnose:* `show aaa common-criteria policy all` lists PW-POLICY, but `show running-config | include username tester`
  shows no policy attached; complexity rules apply only to users bound to a policy.
- *Fix:* `no username tester`, recreate it with `common-criteria-policy PW-POLICY` and a compliant password; keep
  `security passwords min-length 14` as the global floor for every secret.

## 12. Final Solution

| Control | R1 | SW1 |
|---|---|---|
| Local secrets | scrypt (type 9), min-length 14, Common Criteria PW-POLICY on `breakglass` | scrypt, min-length 14 |
| Brute force | `login block-for 300 attempts 5 within 60`, quiet-mode exempt 10.0.99.10, `login delay 2`, local lockout 5 | same (no delay) |
| AAA | TACACS+ TAC-LAB → local; exec + command authorization (1, 15) and accounting | RADIUS RAD-LAB → local; exec authorization (priv-lvl) and accounting |
| Console | Local only, 5-min timeout | Local only, 5-min timeout |
| Password alternative | `automation` via SSH public key, TACACS+ authorization | — |
| Program audit | Leaver and untrained accounts removed, console use reviewed | — |

Configs: [R1 initial](configs/initial/R1.cfg) · [R1 final](configs/final/R1.cfg) · [SW1 final](configs/final/SW1.cfg) ·
[tac_plus.conf](scripts/tac_plus.conf) · [FreeRADIUS snippets](scripts/freeradius-snippets.conf).

## 13. Lessons Learned

- Type 0 and 7 are not protection, type 5 is outdated; use type 9 (scrypt) or 8 and enforce length and complexity.
- Login blocking needs a quiet-mode exception for the jump host, or an attacker can lock out the administrators.
- TACACS+ separates authentication, authorization and accounting and can authorize single commands; RADIUS combines
  authentication and authorization and is the protocol for network access.
- Command authorization follows the privilege level of the command; configure both level 1 and level 15 lists.
- Configure the console list and test a second session before enabling command authorization.
- Password alternatives (keys, certificates, MFA) change the authentication factor; authorization and accounting stay central.
- An access review is evidence-based: accounting records versus training and HR records find what configuration review cannot.

> **ملاحظة:** في TACACS+ يمكن التحكم في كل أمر على حدة وتسجيله، أما RADIUS فيعطي صلاحية واحدة عند تسجيل الدخول فقط؛ لذلك يُفضَّل TACACS+ لإدارة الأجهزة و RADIUS للوصول إلى الشبكة.

### References

- Cisco — Securing User Services Configuration Guide (TACACS+, RADIUS, AAA): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_usr_aaa/configuration/xe-16/sec-usr-aaa-xe-16-book.html>
- Cisco — Common Criteria password policy (Password Strength and Management for Common Criteria): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_usr_aaa/configuration/xe-16/sec-usr-aaa-xe-16-book/sec-usr-aaa-pwd-strength-mgmt-cc.html>
- RFC 8907 — The TACACS+ Protocol: <https://www.rfc-editor.org/rfc/rfc8907>
- RFC 2865 — RADIUS: <https://www.rfc-editor.org/rfc/rfc2865>
- NIST SP 800-63B — Digital Identity Guidelines, Authentication and Lifecycle Management: <https://pages.nist.gov/800-63-4/sp800-63b.html>

## 14. Cleanup and Reset

1. **Return R1 to local login** before removing the server, in this order: under `line vty 0 4` remove
   `authorization commands 1 VTY-AUTH`, `authorization commands 15 VTY-AUTH`, `authorization exec VTY-AUTH`,
   `login authentication VTY-AUTH`; then `no aaa authorization commands 1 VTY-AUTH`, `no aaa authorization commands 15 VTY-AUTH`,
   `no aaa accounting commands 1 default`, `no aaa accounting commands 15 default`, `no aaa group server tacacs+ TAC-LAB`,
   `no tacacs server TAC1`, `no ip ssh pubkey-chain`. Do the RADIUS equivalent on SW1.
2. **Clear blocks and lockouts:** `clear aaa local user lockout all`; quiet mode ends after 300 s.
3. **Full reset:** `write erase`, `delete flash:vlan.dat` (SW1), `crypto key zeroize rsa SSH-KEY`, `reload` without saving.
4. **SRV-AAA:** restore `/etc/tacacs+/tac_plus.conf.orig` and the FreeRADIUS backups, restart both services (or
   `sudo apt-get purge tacacs+ freeradius`), and delete `/var/log/tac_plus.acct` and `/var/log/freeradius/radacct/`.
5. **PC-ADMIN:** delete `~/.ssh/r1_automation*` and remove R1/SW1 from `~/.ssh/known_hosts`.
6. **Emulator project:** delete the GNS3 project or Stop → Wipe → Delete the CML lab.
