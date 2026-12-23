# Lab 14-02 — Device Access Fundamentals: Lines, Local Users, Privilege Levels and RADIUS AAA

**Scope:** Exam — ENCOR 350-401 v1.2

| Item | Value |
|---|---|
| Lab ID | `encor-lab-14-02-device-access-local-radius` |
| Track / Module | CCNP ENCOR — [14 Network Security](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Catalyst 8000V 17.x (CML reference image; IOL-XE on CML-Free, IOSv 15.9 also works), Ubuntu + FreeRADIUS 3 (free), Linux SSH client (free). 3 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 5.1.a Lines and local user authentication, 5.1.b Authentication and authorization using AAA |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Store local credentials with scrypt (type 9) hashes and explain why type 7 and type 5 are not enough.
- Create a help-desk role at privilege level 5 and move selected commands to that level.
- Harden the console and VTY lines: timeouts, SSH v2 only, `access-class`, no outbound transport, unused VTYs closed.
- Slow down password guessing with `login block-for`, `login delay` and a quiet-mode exception for the management subnet.
- Enable AAA with a FreeRADIUS server for SSH logins, receive the privilege level from RADIUS, account exec sessions and fall back to the local database only when the server does not answer.

## 2. Scenario

A branch router was installed with a shared `enable password` and Telnet open on every VTY.
The security team asks for named administrator accounts, a restricted role for the help desk
that may clear counters and read ACL hit counts but not change the configuration, SSH from the
management LAN only, and central authentication so that leavers can be disabled in one place.
The console must keep working even if the RADIUS server is down.

## 3. Required Devices

| Device | Role | Suggested image | Qty |
|---|---|---|---|
| R1 | Managed router, RADIUS client (NAS) | Catalyst 8000V 17.x (CML reference platform); CML-Free: IOL-XE; IOSv 15.9 accepts the same commands except interface names | 1 |
| ADMIN-PC | Administrator workstation, SSH client | Ubuntu 22.04/24.04 (free) | 1 |
| SRV-AAA | RADIUS server | Ubuntu 22.04/24.04 with `freeradius` and `freeradius-utils` (free) | 1 |

All software is free except the Cisco image, which you must obtain legally (CML Personal/Free
or your own licence). No image download links are provided.

## 4. Topology

```mermaid
flowchart LR
    ADMIN["ADMIN-PC<br/>eth0 10.0.99.50/24"] -- "10.0.99.0/24 (MGMT)" --- R1["R1 (Cat8000v)<br/>Gi1 10.0.99.1<br/>Gi2 10.0.100.1<br/>Lo0 10.0.0.1"]
    R1 -- "Gi2 — 10.0.100.0/24 — eth0" --- AAA["SRV-AAA<br/>FreeRADIUS 10.0.100.20<br/>UDP 1812/1813"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Loopback0 | 10.0.0.1/32 | Router ID |
| R1 | GigabitEthernet1 | 10.0.99.1/24 | Management LAN |
| R1 | GigabitEthernet2 | 10.0.100.1/24 | Server LAN, RADIUS source address |
| ADMIN-PC | eth0 | 10.0.99.50/24, gateway 10.0.99.1 | Only subnet allowed to SSH |
| SRV-AAA | eth0 | 10.0.100.20/24, gateway 10.0.100.1 | FreeRADIUS auth 1812, acct 1813 |

## 6. VLAN Table

Not applicable — all links are routed point-to-LAN connections without VLAN tagging.

## 7. Configuration Files

| Device | File |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| SRV-AAA | [configs/final/SRV-AAA/clients.conf](configs/final/SRV-AAA/clients.conf) — RADIUS client entry |
| SRV-AAA | [configs/final/SRV-AAA/authorize](configs/final/SRV-AAA/authorize) — users and reply attributes |

Every secret is the placeholder `CHANGE_ME_LAB_ONLY`. Replace it in your lab with a value of at
least 10 characters (the router enforces `security passwords min-length 10`) and do not commit it.

## 8. Implementation Steps

**Task 1 — Addressing and a lockout-safe console.** Configure Gi1, Gi2 and Loopback0 as in the
table and give the Linux hosts their addresses (`sudo ip addr add 10.0.99.50/24 dev eth0`,
`sudo ip route add default via 10.0.99.1`). Keep a console session open for the whole lab.

```text
line con 0
 exec-timeout 5 0
 logging synchronous
```

**Task 2 — Local credentials with strong hashes.**

```text
security passwords min-length 10
enable algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
username helpdesk privilege 5 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
```

To see the difference between storage types, create a throw-away user with the legacy
`password` keyword, then turn on `service password-encryption`:

```text
username legacy password CHANGE_ME_LAB_ONLY
service password-encryption
do show running-config | include ^username
no username legacy
```

Record which lines show `secret 9` and which show `password 7`. Type 7 is a reversible
obfuscation; type 9 (scrypt) is a one-way, salted, memory-hard hash.

**Task 3 — Help-desk privilege level.** Move two commands to level 5 so that `helpdesk`
can use them without seeing the configuration:

```text
privilege exec level 5 clear counters
privilege exec level 5 show ip access-lists
```

**Task 4 — SSH and VTY hardening.** Generate the key in exec mode, then configure SSH and the lines:

```text
R1# crypto key generate rsa modulus 3072 label R1-SSH
R1(config)# ip domain name lab.example.com
ip ssh version 2
ip ssh rsa keypair-name R1-SSH
ip ssh time-out 60
ip ssh authentication-retries 3
ip access-list standard VTY-MGMT
 10 permit 10.0.99.0 0.0.0.255
 20 deny any log
line vty 0 4
 access-class VTY-MGMT in
 exec-timeout 10 0
 login local
 transport input ssh
 transport output none
line vty 5 15
 transport input none
 transport output none
no ip http server
no ip http secure-server
```

`login local` is temporary; Task 6 replaces it with an AAA method list.

**Task 5 — Login abuse protection.**

```text
login block-for 120 attempts 3 within 60
login quiet-mode access-class VTY-MGMT
login delay 2
login on-failure log
login on-success log
```

After three failures in 60 s the router refuses logins for 120 s (quiet mode) except from the
sources permitted by `VTY-MGMT`, so a guessing attack from elsewhere cannot lock out the admins.

**Task 6 — FreeRADIUS server.** On SRV-AAA:

```bash
sudo apt-get update && sudo apt-get install -y freeradius freeradius-utils
sudoedit /etc/freeradius/3.0/clients.conf          # add the "client R1 { ... }" block from configs/final/SRV-AAA/clients.conf
sudoedit /etc/freeradius/3.0/mods-config/files/authorize   # add alice and bob at the top
sudo systemctl stop freeradius
sudo freeradius -X        # foreground debug mode; leave it running in its own terminal
radtest alice CHANGE_ME_LAB_ONLY 127.0.0.1 0 testing123   # second terminal; localhost client is predefined
```

`radtest` must print `Received Access-Accept` with `Cisco-AVPair = "shell:priv-lvl=15"`.

**Task 7 — AAA on R1.** Build the escape hatch first (console list), then the RADIUS lists:

```text
aaa new-model
aaa authentication login CON-LOCAL local
aaa authorization console
aaa authorization exec CON-LOCAL local
line con 0
 login authentication CON-LOCAL
 authorization exec CON-LOCAL
!
radius server FR1
 address ipv4 10.0.100.20 auth-port 1812 acct-port 1813
 timeout 3
 retransmit 2
 key CHANGE_ME_LAB_ONLY
aaa group server radius RAD-MGMT
 server name FR1
 ip radius source-interface GigabitEthernet2
aaa authentication login VTY-RAD group RAD-MGMT local
aaa authorization exec VTY-RAD group RAD-MGMT local if-authenticated
aaa accounting exec VTY-RAD start-stop group RAD-MGMT
aaa session-id common
line vty 0 4
 login authentication VTY-RAD
 authorization exec VTY-RAD
 accounting exec VTY-RAD
```

Without `aaa authorization exec`, IOS ignores both the RADIUS `shell:priv-lvl` attribute and the
local `privilege` keyword after `aaa new-model`, and every user lands at level 1.

**Task 8 — Test the method lists.**

1. From R1: `test aaa group RAD-MGMT alice CHANGE_ME_LAB_ONLY new-code` → accepted.
2. From ADMIN-PC: `ssh alice@10.0.99.1`, then `show privilege` → 15.
3. `ssh bob@10.0.99.1`, then `show privilege` → 5; `clear counters` works; `configure terminal` is rejected.
4. Stop FreeRADIUS (`Ctrl+C` in the debug terminal). `ssh netadmin@10.0.99.1` succeeds after the
   RADIUS timeout (local fallback). `ssh alice@10.0.99.1` fails: alice exists only on the server.
5. Start `freeradius -X` again and confirm `show aaa servers` returns to `UP`.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show running-config \| include ^username\|^enable` | R1 | Only `secret 9` hashes remain |
| `show privilege` | R1 (each user) | alice 15, bob and helpdesk 5 |
| `show line vty 0 4 \| include Allowed\|Access` | R1 | SSH-only input, VTY-MGMT access class |
| `show ip ssh` | R1 | SSH 2.0 enabled, key R1-SSH in use |
| `show login` | R1 | block-for parameters, quiet-mode ACL, current state |
| `show login failures` | R1 | Failed attempts with source address and user |
| `show ip access-lists VTY-MGMT` | R1 | Permit hits from 10.0.99.50; deny hits from other sources |
| `show aaa servers` | R1 | FR1 state UP, authentication and accounting counters |
| `show aaa sessions` / `show users` | R1 | Active AAA session with the RADIUS user |
| `freeradius -X` output | SRV-AAA | Access-Request from 10.0.100.1, Access-Accept with the AVPair, Accounting-Request Start/Stop |

## 10. Expected Output

Representative output (counters, times and hashes will differ):

```text
R1# show running-config | include ^username|^enable
enable secret 9 $9$Wq3c...
username netadmin privilege 15 secret 9 $9$e1Lk...
username helpdesk privilege 5 secret 9 $9$7xQm...
```

```text
R1# show login
     A login delay of 2 seconds is applied.
     Quiet-Mode access list VTY-MGMT is applied.
     All successful login is logged.
     All failed login is logged.

     Router enabled to watch for login Attacks.
     If more than 3 login failures occur in 60 seconds or less,
     logins will be disabled for 120 seconds.

     Router presently in Normal-Mode.
```

```text
R1# show aaa servers
RADIUS: id 1, priority 1, host 10.0.100.20, auth-port 1812, acct-port 1813, hostname FR1
     State: current UP, duration 912s, previous duration 0s
     Dead: total time 0s, count 0
     Authen: request 4, timeouts 0, failover 0, retransmission 0
             Response: accept 3, reject 1, challenge 0
     Account: request 6, timeouts 0, failover 0, retransmission 0
```

```text
(0) Received Access-Request Id 41 from 10.0.100.1:54613 to 10.0.100.20:1812 length 87
(0)   User-Name = "bob"
(0)   NAS-IP-Address = 10.0.100.1
...
(0) Sent Access-Accept Id 41 from 10.0.100.20:1812 to 10.0.100.1:54613 length 0
(0)   Service-Type = NAS-Prompt-User
(0)   Cisco-AVPair = "shell:priv-lvl=5"
```

```text
R1# show privilege
Current privilege level is 5
R1# configure terminal
                   ^
% Invalid input detected at '^' marker.
```

## 11. Troubleshooting Scenarios

**Fault A — RADIUS users always land at privilege 1**

- *Break it:* `no aaa authorization exec VTY-RAD group RAD-MGMT local if-authenticated`.
- *Symptoms:* alice logs in but `show privilege` shows 1 and the prompt is `R1>`.
- *Diagnose:* `show running-config | section aaa`; in `freeradius -X` the Access-Accept still carries `shell:priv-lvl=15`, so the server is not the problem.
- *Root cause:* the privilege level is an authorization attribute; without exec authorization IOS never applies it.
- *Fix:* restore the exec authorization list and keep `authorization exec VTY-RAD` on the VTYs.

**Fault B — Wrong shared secret: rejects, not fallback**

- *Break it:* on R1, `radius server FR1` → `key WRONG_LAB_VALUE` (leave the server as is).
- *Symptoms:* alice and netadmin are both rejected over SSH; `test aaa` returns "User rejected".
- *Diagnose:* `freeradius -X` warns about unprintable characters in the password and suggests checking the shared secret; `show aaa servers` counts *reject*, not *timeouts*.
- *Root cause:* the User-Password attribute is decrypted with the wrong key, so the server answers Access-Reject. A reject is a final answer — the `local` method is tried only when the server does not respond.
- *Fix:* set the same key on both sides. Use the console (CON-LOCAL) to recover.

**Fault C — Unknown client after a source change**

- *Break it:* in `aaa group server radius RAD-MGMT`, set `ip radius source-interface Loopback0`.
- *Symptoms:* SSH logins pause for about 9 s (3 s × 3 tries) and then succeed only for local users.
- *Diagnose:* FreeRADIUS prints "Ignoring request ... from unknown client 10.0.0.1"; `show aaa servers` shows timeouts and the server marked DEAD.
- *Root cause:* RADIUS servers identify a NAS by source IP; 10.0.0.1 is not in `clients.conf` (and SRV-AAA has no route back to it).
- *Fix:* restore Gi2 as the source, or add a client entry for 10.0.0.1 plus a return route.

**Fault D — Administrators locked out by quiet mode**

- *Break it:* `no login quiet-mode access-class VTY-MGMT`, then make three bad SSH attempts from ADMIN-PC.
- *Symptoms:* for 120 s every SSH attempt is refused, including correct credentials from 10.0.99.50.
- *Diagnose:* `show login` → "Router presently in Quiet-Mode"; log `%SEC_LOGIN-1-QUIET_MODE_ON`.
- *Fix:* re-apply the quiet-mode access class so the management subnet stays exempt.

**Fault E — SSH refused from the admin PC**

- *Break it:* change line 10 of VTY-MGMT to `permit 10.0.98.0 0.0.0.255`.
- *Symptoms:* `ssh: connect to host 10.0.99.1 port 22: Connection refused` or the connection closes immediately.
- *Diagnose:* `show ip access-lists VTY-MGMT` — the `deny any log` line counts the attempts; `%SEC-6-IPACCESSLOGNP` in the log.
- *Fix:* correct the subnet. An `access-class` filters connections to the line, not transit traffic.

## 12. Final Solution

R1 stores only scrypt hashes, has a level-5 help-desk role, a console that always authenticates
locally and VTYs that accept SSH v2 only from 10.0.99.0/24, with login-attack protection that
exempts the management subnet. SSH logins use the RADIUS group `RAD-MGMT` (source Gi2) with local
fallback; RADIUS sets the privilege level through exec authorization, and sessions are accounted.
Configs: [R1](configs/final/R1.cfg) · [clients.conf](configs/final/SRV-AAA/clients.conf) · [authorize](configs/final/SRV-AAA/authorize).

## 13. Lessons Learned

- Create the local console method list before `aaa new-model` reaches the VTYs; keep a console session open.
- `secret` with scrypt is the only acceptable storage today; `service password-encryption` only hides type 7.
- Fallback to `local` happens on *error/timeout*, never on *reject*.
- Privilege levels from RADIUS or the local database need exec authorization once AAA is enabled.
- `login block-for` without a quiet-mode exception can be turned into a denial of service against your own admins.

> **ملاحظة:** الانتقال إلى الطريقة التالية (local) يحدث فقط إذا لم يستجب خادم RADIUS، أما الرفض (Access-Reject) فهو نهائي.

## 14. Cleanup and Reset

1. From the console: `no aaa new-model` (removes method lists from the lines), `no radius server FR1`, `no aaa group server radius RAD-MGMT`.
2. `no login block-for`, `no username helpdesk`, `no privilege exec level 5 clear counters`, `no privilege exec level 5 show ip access-lists`.
3. `crypto key zeroize rsa R1-SSH` if you want to repeat the key generation step.
4. On SRV-AAA remove the `client R1` block and the alice/bob entries, then `sudo systemctl restart freeradius` (or revert the VM snapshot).
5. Full reset: `write erase` and `reload` without saving. GNS3: delete the project or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-02-device-access-local-radius --replace`. CML: Stop → Wipe → Delete.
