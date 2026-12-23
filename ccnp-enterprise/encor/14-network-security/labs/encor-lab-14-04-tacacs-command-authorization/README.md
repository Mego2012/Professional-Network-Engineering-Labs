# Lab 14-04 — Centralized Device Administration: TACACS+ Command Authorization and Accounting vs RADIUS

**Scope:** Exam — ENCOR 350-401 v1.2

| Item | Value |
|---|---|
| Lab ID | `encor-lab-14-04-tacacs-command-authorization` |
| Track / Module | CCNP ENCOR — [14 Network Security](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | 2 × Catalyst 8000V 17.x (CML reference image; IOL-XE on CML-Free), Ubuntu 22.04 with `tacacs+` and `freeradius` (free), Linux admin PC with Wireshark (free). 4 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 5.1.a Lines and local user authentication, 5.1.b Authentication and authorization using AAA |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Configure TACACS+ for login, enable, exec, command (levels 1 and 15) and configuration-command authorization.
- Build two administrative roles on the server: full administrators and a NOC role that is privilege 15 but restricted to an allow-list.
- Account every command and read the server's accounting log to reconstruct a session.
- Compare TACACS+ and RADIUS for device administration by configuring both and capturing their packets.
- Design the line configuration (console local-only, VTY method lists, absolute timeout) and the break-glass account, and prove how `local` and `if-authenticated` behave when the server fails.

## 2. Scenario

After Lab 14-02 the company grows: a NOC team needs to run `show`, `ping`, `traceroute` and
`clear counters` on every router but must never enter configuration mode or read stored
configurations, and the auditors want a per-command trail. The security architect asks you to
evaluate TACACS+ (R1) against the existing RADIUS design (R2) and to document exactly what
happens to permissions when the AAA server is unreachable.

## 3. Required Devices

| Device | Role | Suggested image | Qty |
|---|---|---|---|
| R1 | TACACS+ client | Catalyst 8000V 17.x (CML reference); CML-Free: IOL-XE | 1 |
| R2 | RADIUS client for comparison | Catalyst 8000V 17.x; CML-Free: IOL-XE | 1 |
| ADMIN-PC | Administrator, packet capture | Ubuntu 22.04 with OpenSSH client and Wireshark (free) | 1 |
| SRV-AAA | TACACS+, RADIUS and syslog server | Ubuntu 22.04 with `tacacs+` (tac_plus F4.0.4) and `freeradius` (free) | 1 |

> **Package note:** the `tacacs+` package is in Ubuntu 22.04 *universe*. If your release lacks it,
> build `tac_plus-ng` (Marc Huber's event-driven servers) from source; its configuration language differs,
> so translate the two groups and keep the same behaviour.

## 4. Topology

```mermaid
flowchart LR
    ADMIN["ADMIN-PC<br/>10.0.99.50"] -- "Gi1 — 10.0.99.0/24" --- R1["R1 (TACACS+)<br/>Gi1 10.0.99.1<br/>Gi2 10.0.100.1<br/>Gi3 10.255.0.1<br/>Lo0 10.0.0.1"]
    R1 -- "Gi2 — 10.0.100.0/24" --- AAA["SRV-AAA 10.0.100.20<br/>tac_plus TCP 49<br/>FreeRADIUS UDP 1812/1813<br/>rsyslog UDP 514"]
    R1 -- "Gi3 — 10.255.0.0/30 — Gi1" --- R2["R2 (RADIUS)<br/>Gi1 10.255.0.2<br/>Lo0 10.0.0.2"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Notes |
|---|---|---|---|
| R1 | Lo0 / Gi1 / Gi2 / Gi3 | 10.0.0.1/32, 10.0.99.1/24, 10.0.100.1/24, 10.255.0.1/30 | TACACS+ source Gi2 |
| R2 | Lo0 / Gi1 | 10.0.0.2/32, 10.255.0.2/30 | RADIUS source Gi1, default via 10.255.0.1 |
| ADMIN-PC | eth0 | 10.0.99.50/24 | default via 10.0.99.1 |
| SRV-AAA | eth0 | 10.0.100.20/24 | default via 10.0.100.1 |

## 6. VLAN Table

Not applicable — routed interfaces only.

## 7. Configuration Files

| Device | File |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| SRV-AAA | [configs/final/SRV-AAA/tac_plus.conf](configs/final/SRV-AAA/tac_plus.conf) |
| SRV-AAA | [configs/final/SRV-AAA/freeradius-excerpt.conf](configs/final/SRV-AAA/freeradius-excerpt.conf) |

## 8. Implementation Steps

**Task 1 — Addressing, SSH keys and the break-glass path.** Address all devices, generate RSA keys
(`crypto key generate rsa modulus 3072 label R1-SSH` / `R2-SSH`), configure `ip ssh version 2`.
On both routers create the only local account and the console list **before** anything else:

```text
username breakglass privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
aaa new-model
aaa authentication login CON-LOCAL local
aaa authorization console
aaa authorization exec CON-LOCAL local
line con 0
 login authentication CON-LOCAL
 authorization exec CON-LOCAL
 exec-timeout 5 0
```

Write the break-glass password on paper in a sealed envelope in a real network; here keep the console session open.

**Task 2 — TACACS+ server.** On SRV-AAA:

```bash
sudo apt-get install -y tacacs+ freeradius freeradius-utils rsyslog
sudoedit /etc/tacacs+/tac_plus.conf     # content of configs/final/SRV-AAA/tac_plus.conf
sudo tac_plus -P -C /etc/tacacs+/tac_plus.conf   # -P parses and checks the file only
sudo systemctl restart tacacs_plus
sudo ss -ltnp | grep ':49'
```

**Task 3 — TACACS+ client on R1.**

```text
tacacs server TAC1
 address ipv4 10.0.100.20
 key CHANGE_ME_LAB_ONLY
 timeout 3
aaa group server tacacs+ TAC-GRP
 server name TAC1
 ip tacacs source-interface GigabitEthernet2
aaa authentication login VTY-TAC group TAC-GRP local
aaa authentication enable default group TAC-GRP enable
aaa authorization exec VTY-TAC group TAC-GRP local if-authenticated
aaa authorization commands 1 VTY-TAC group TAC-GRP local if-authenticated
aaa authorization commands 15 VTY-TAC group TAC-GRP local if-authenticated
aaa authorization config-commands
aaa accounting exec VTY-TAC start-stop group TAC-GRP
aaa accounting commands 1 VTY-TAC start-stop group TAC-GRP
aaa accounting commands 15 VTY-TAC start-stop group TAC-GRP
aaa session-id common
```

Test before touching the lines: `test aaa group TAC-GRP alice CHANGE_ME_LAB_ONLY legacy`.

**Task 4 — Line design on R1.**

```text
ip access-list standard VTY-MGMT
 10 permit 10.0.99.0 0.0.0.255
 20 deny   any log
line vty 0 4
 access-class VTY-MGMT in
 exec-timeout 10 0
 absolute-timeout 60
 login authentication VTY-TAC
 authorization exec VTY-TAC
 authorization commands 1 VTY-TAC
 authorization commands 15 VTY-TAC
 accounting exec VTY-TAC
 accounting commands 1 VTY-TAC
 accounting commands 15 VTY-TAC
 transport input ssh
 transport output ssh
line vty 5 15
 transport input none
```

`absolute-timeout 60` ends any session after one hour even if active; `exec-timeout` ends idle ones.

**Task 5 — Test the roles.**

1. `ssh alice@10.0.99.1` → `show privilege` = 15; `configure terminal`, `interface Loopback99`, `exit`, `no interface Loopback99` all succeed.
2. `ssh carol@10.0.99.1` → `show privilege` = 15, but:
   - `show ip interface brief`, `ping 10.0.0.2`, `clear counters` → allowed;
   - `show running-config`, `configure terminal`, `reload`, `clear ip route *` → `Command authorization failed.`
3. As alice, type `enable` from a level-1 prompt (log in as a temporary level-1 user if you want to test it) and authenticate with the TACACS+ enable password.

**Task 6 — Read the accounting trail.** On SRV-AAA: `sudo tail -f /var/log/tac_plus.acct`. Repeat a few
commands as carol and alice. Reconstruct who ran what, on which device (NAS address 10.0.100.1), from which
client (rem_addr 10.0.99.50) and when. Also enable the router-side archive log:

```text
archive
 log config
  logging enable
  notify syslog contenttype plaintext
  hidekeys
```

and compare `show archive log config all` with the TACACS+ accounting records.

**Task 7 — RADIUS on R2 for comparison.** Add the R2 client and alice to FreeRADIUS
([freeradius-excerpt.conf](configs/final/SRV-AAA/freeradius-excerpt.conf)), apply R2.cfg, and log in as alice.
Try to restrict a single command on R2: there is no mechanism — RADIUS can return a privilege level, and you
would have to move commands between levels locally on every router (`privilege exec level ...`).

**Task 8 — Capture and compare.** On SRV-AAA run
`sudo tcpdump -i eth0 -w /tmp/aaa.pcap 'tcp port 49 or udp port 1812 or udp port 1813'`, log in to R1
and R2 once each, run two commands on R1, stop the capture and open it in Wireshark:

- RADIUS Access-Request: `User-Name` readable, `User-Password` obfuscated, Accounting-Request attributes readable.
- TACACS+: header readable (type, seq, session id), body shown as encrypted. Enter the shared key under
  *Preferences → Protocols → TACACS+ → Encryption key* and the authorization request now shows `cmd=show cmd-arg=running-config`.

**Task 9 — Failure behaviour.** With carol logged in, stop the server (`sudo systemctl stop tacacs_plus`):

1. In carol's existing session run `show running-config` → allowed: TACACS+ errors, `local` cannot authorize an
   unknown user, and `if-authenticated` grants the command because the session was authenticated.
2. Open a new SSH session as carol → fails (not in the local database). As `breakglass` → works after the timeout.
3. Record the trade-off in your notes, then start the server again.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show tacacs` | R1 | Server 10.0.100.20, socket opens/closes, packets, errors |
| `show aaa servers` | R1, R2 | State UP; authen/author/account counters |
| `show aaa method-lists all` | R1 | Lists and their method order |
| `show running-config \| section line vty` | R1 | Per-line method lists, timeouts, access-class |
| `debug aaa authorization` + `debug tacacs` | R1 (lab only) | Each command sent for authorization, PASS_ADD / FAIL |
| `sudo tail /var/log/tac_plus.acct` | SRV-AAA | One record per command with user, NAS, rem_addr, priv-lvl |
| `show archive log config all` | R1 | Configuration changes per user |
| Wireshark TACACS+ / RADIUS | ADMIN-PC | Encrypted body vs readable attributes |

## 10. Expected Output

Representative output (times and counters differ):

```text
R1# show tacacs

Tacacs+ Server - public  :
               Server name: TAC1
            Server address: 10.0.100.20
               Server port: 49
              Socket opens:         38
             Socket closes:         38
             Socket aborts:          0
             Socket errors:          0
           Socket Timeouts:          0
   Failed Connect Attempts:          0
        Total Packets Sent:        114
        Total Packets Recv:        114
```

```text
R1#show running-config
Command authorization failed.
```

```text
Dec 15 10:42:07 10.0.100.1 carol tty2 10.0.99.50 stop task_id=37 timezone=UTC service=shell start_time=1765795327 priv-lvl=15 cmd=show ip interface brief <cr>
Dec 15 10:42:19 10.0.100.1 alice tty2 10.0.99.50 stop task_id=38 timezone=UTC service=shell start_time=1765795339 priv-lvl=15 cmd=configure terminal <cr>
Dec 15 10:42:31 10.0.100.1 alice tty2 10.0.99.50 stop task_id=40 timezone=UTC service=shell start_time=1765795351 priv-lvl=15 cmd=interface Loopback99 <cr>
```

```text
R1# debug aaa authorization
AAA/AUTHOR/CMD(1234567): user=carol
AAA/AUTHOR/CMD(1234567): send AV service=shell
AAA/AUTHOR/CMD(1234567): send AV cmd=show
AAA/AUTHOR/CMD(1234567): send AV cmd-arg=running-config
AAA/AUTHOR/CMD(1234567): send AV cmd-arg=<cr>
AAA/AUTHOR (1234567): Post authorization status = FAIL
```

## 11. Troubleshooting Scenarios

**Fault A — Configuration commands bypass authorization**

- *Break it:* `no aaa authorization config-commands`.
- *Symptoms:* carol still cannot enter `configure terminal`, but if someone gives her a config prompt (e.g. alice leaves one open), commands inside config mode are no longer checked or accounted per line.
- *Diagnose:* `debug aaa authorization` shows no requests for `interface ...` commands; accounting log lacks them.
- *Fix:* restore `aaa authorization config-commands` (and accounting at level 15).

**Fault B — Everyone denied after a key change**

- *Break it:* change `key` under `tacacs server TAC1` only.
- *Symptoms:* logins fall back to local after a pause; `show tacacs` shows socket errors; tac_plus logs a decryption/"invalid key" style error.
- *Root cause:* the body cannot be decrypted, so the server drops the session; IOS treats it as an error, not a reject.
- *Fix:* align the keys; consider per-server keys documented in the password vault.

**Fault C — NOC user can reload the router**

- *Break it:* in the `noc` group change `default service = deny` to `permit` and restart tac_plus.
- *Symptoms:* carol can run `reload`, `configure terminal` and every unlisted command.
- *Diagnose:* `debug aaa authorization` shows PASS_ADD for unlisted commands; read the group definition.
- *Fix:* restore `default service = deny` — allow-lists must fail closed.

**Fault D — Admin lands at level 1 on R2**

- *Break it:* on R2 `no aaa authorization exec VTY-RAD ...`.
- *Symptoms:* alice gets `R2>`; on R1 alice is still 15.
- *Diagnose:* compare `show running-config | include authorization` on both routers; the RADIUS reply still carries `shell:priv-lvl=15`.
- *Fix:* restore exec authorization on R2 and the line.

**Fault E — Locked out of the console**

- *Break it:* `aaa authentication login default group TAC-GRP` and remove `login authentication CON-LOCAL` from `line con 0`, then stop the server.
- *Symptoms:* console login impossible.
- *Recovery:* in the emulator, reload with the configuration register set to ignore startup-config (password recovery); in production this is an outage. Prevention: keep the console on a local-only list.

## 12. Final Solution

R1: TACACS+ group TAC-GRP (source Gi2) for login, enable, exec, commands 1/15 and config commands, with
start-stop accounting for exec and commands; local `breakglass` fallback; console local-only; VTYs SSH-only from
10.0.99.0/24 with idle and absolute timeouts. Server roles `netadmins` (everything) and `noc` (allow-list, fail
closed). R2: RADIUS group RAD-MGMT with exec authorization and accounting only. Configs: [R1](configs/final/R1.cfg) ·
[R2](configs/final/R2.cfg) · [tac_plus.conf](configs/final/SRV-AAA/tac_plus.conf) · [FreeRADIUS](configs/final/SRV-AAA/freeradius-excerpt.conf).

## 13. Lessons Learned

- TACACS+ separates authentication, authorization and accounting and authorizes every command; RADIUS can only hand out a privilege level.
- Privilege 15 + command authorization is a cleaner role model than moving commands between local levels on every device.
- `if-authenticated` keeps operators working during an outage but removes command restrictions for existing sessions — decide consciously.
- TACACS+ encrypts the whole body; RADIUS hides only the password, so user names and accounting data travel in clear.
- Correlate server accounting with the router's `archive log config` for an audit trail that survives a server outage.

> **ملاحظة:** TACACS+ يشفّر جسم الرسالة كاملاً ويفوّض كل أمر على حدة، بينما RADIUS يشفّر كلمة المرور فقط ويمنح مستوى صلاحية واحداً.

## 14. Cleanup and Reset

1. On both routers, from the console: `no aaa new-model`, `no tacacs server TAC1` / `no radius server FR1`, remove the server groups and `no archive`.
2. On SRV-AAA: `sudo systemctl stop tacacs_plus freeradius`, restore the original `/etc/tacacs+/tac_plus.conf` and FreeRADIUS files (or revert the VM snapshot), delete `/tmp/aaa.pcap` and truncate `/var/log/tac_plus.acct`.
3. Full reset: `write erase` + `reload` without saving. GNS3: delete or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-04-tacacs-command-authorization --replace`. CML: Stop → Wipe → Delete.
