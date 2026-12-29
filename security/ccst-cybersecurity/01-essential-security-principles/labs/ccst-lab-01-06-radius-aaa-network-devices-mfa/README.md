# Lab 01-06 — Centralised AAA for Network Devices with RADIUS and an MFA Jump Host

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-01-06-radius-aaa-network-devices-mfa` |
| Track / Module | Security — CCST Cybersecurity — [01 Essential Security Principles](../../README.md) |
| Level | 2 Intermediate — AAA applied to real network devices, with roles, accounting, fallback and MFA |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | GNS3, EVE-NG, CML (router + Linux nodes); VirtualBox for the Linux VMs if you bridge them into the emulator |
| Requirements | Cisco IOSv 15.9 (licensed CML reference image) or IOL-XE in CML-Free; Ubuntu Server 24.04 (AAA1, JUMP1) and Ubuntu Desktop/Kali (WS1) — free |
| Exam mapping | CCST Cybersecurity 100-160 — 1.3 |
| Validation status | Static review — IOS and FreeRADIUS syntax checked against vendor documentation, not executed on an emulator |

> **Legal and ethics:** all logins, failed-login tests and debug captures happen on devices you built for this lab.
> Every secret in the files is the placeholder `CHANGE_ME_LAB_ONLY`; replace it with a lab-only value and never reuse
> it anywhere real.

## 1. Objective

- Replace a shared local router login with **centralised authentication** against a RADIUS server.
- Return a **role** from RADIUS (`Cisco-AVPair = "shell:priv-lvl=15"` or `=1`) and prove that **authorization** is a
  separate step that must be enabled on the device (`aaa authorization exec`).
- Record every management session with RADIUS **accounting** (start/stop, session time, NAS address).
- Keep a **break-glass** local account that works only when the RADIUS server is unreachable — and prove the
  difference between "server down" (fallback) and "server says no" (no fallback).
- Force all administrator access through a **jump host** that requires **MFA**: SSH key + RADIUS password + TOTP.
- Diagnose five injected AAA faults with `debug radius`, `freeradius -X`, `show aaa servers` and logs.

## 2. Scenario

In Lab 01-03 you built AAA1 and tested it with `radtest`. The auditor's next finding is about the network itself:
"Every router uses the same local `admin` account, reachable by Telnet from the user LAN; nobody knows who changed
what." Your job: make R1 ask AAA1 who is logging in, give engineers and help-desk staff different rights, keep a
record of every session, keep an emergency way in if AAA1 fails, and allow management only from a hardened jump
host with MFA.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| R1 | Router: gateway between users and management, RADIUS client, SSH target | IOSv 15.9 (CML/GNS3/EVE-NG); IOL-XE in CML-Free | 1 / 512 MB | 1 |
| AAA1 | FreeRADIUS 3.2 server (reuse from Lab 01-03) | Ubuntu Server 24.04 LTS | 1 / 1 GB | 1 |
| JUMP1 | MFA jump host (bastion) | Ubuntu Server 24.04 LTS + `libpam-radius-auth`, `libpam-google-authenticator` | 1 / 1 GB | 1 |
| WS1 | Administrator workstation | Ubuntu Desktop 24.04 or Kali, `openssh-client`, `oathtool` | 2 / 2 GB | 1 |
| SW-USERS, SW-MGMT | Unmanaged segments | GNS3 Ethernet switch / CML unmanaged switch | — | 2 |

IOSv is a licensed image (CML Personal or Enterprise). The free alternatives are IOL-XE in CML-Free or any IOS
router you own; Packet Tracer supports `aaa new-model` and RADIUS but not the external FreeRADIUS server.

## 4. Topology

```mermaid
flowchart LR
    WS1["WS1<br/>eth0 10.10.10.21/24<br/>GW 10.10.10.1"] --- SWU(["SW-USERS<br/>10.10.10.0/24"])
    SWU -- "Gi0/0 10.10.10.1<br/>ACL USERS-TO-MGMT in" --- R1["R1 IOSv<br/>RADIUS client<br/>VTY: SSH from JUMP1 only"]
    R1 -- "Gi0/1 10.10.99.1" --- SWM(["SW-MGMT<br/>10.10.99.0/24"])
    SWM --- AAA1["AAA1 FreeRADIUS<br/>eth0 10.10.99.10<br/>UDP 1812/1813"]
    SWM --- JUMP1["JUMP1 bastion<br/>eth0 10.10.99.20<br/>key + RADIUS password + TOTP"]
```

Administrator path: `WS1 → (SSH, MFA) → JUMP1 → (SSH, RADIUS) → R1`. RADIUS path: `R1 Gi0/1 → AAA1` and
`JUMP1 → AAA1`.

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.10.10.1/24 | — | User LAN gateway |
| R1 | GigabitEthernet0/1 | 10.10.99.1/24 | — | Management LAN, RADIUS source interface |
| AAA1 | eth0 | 10.10.99.10/24 | 10.10.99.1 | FreeRADIUS, syslog receiver |
| JUMP1 | eth0 | 10.10.99.20/24 | 10.10.99.1 | Jump host |
| WS1 | eth0 | 10.10.10.21/24 | 10.10.10.1 | Administrator workstation |

## 6. VLAN Table

Not applicable — two routed segments on unmanaged switches. VLAN-based management separation is built in
Module 02 (Lab 02-07).

## 7. Configuration Files

| File | Where it goes | Purpose |
|---|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg) | R1 | Starting point: shared local `admin`, Telnet + SSH from anywhere |
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | AAA with RADIUS, method lists, accounting, ACLs, break-glass user |
| [configs/clients-netdevices.conf](configs/clients-netdevices.conf) | AAA1 `/etc/freeradius/3.0/clients.conf` | RADIUS clients R1 and JUMP1 |
| [configs/authorize-netadmins.conf](configs/authorize-netadmins.conf) | AAA1 `mods-config/files/authorize` | Users and their roles (privilege level) |
| [configs/pam_radius_auth.conf](configs/pam_radius_auth.conf) | JUMP1 `/etc/pam_radius_auth.conf` | PAM → RADIUS server and secret |
| [configs/jump1-sshd-mfa.conf](configs/jump1-sshd-mfa.conf) | JUMP1 `/etc/ssh/sshd_config.d/` | Key + keyboard-interactive, group restriction |
| [configs/jump1-pam-sshd.snippet](configs/jump1-pam-sshd.snippet) | JUMP1 `/etc/pam.d/sshd` | RADIUS password + TOTP |

## 8. Implementation Steps

### Task 1 — Build the baseline and record the problem

1. Paste [configs/initial/R1.cfg](configs/initial/R1.cfg) on R1, set host addresses and gateways as in section 5.
2. On R1: `crypto key generate rsa modulus 2048`, then from WS1 try `telnet 10.10.10.1` and
   `ssh admin@10.10.10.1`. Both work from the user LAN with one shared account — write down the three problems:
   shared identity, cleartext Telnet, no record of who logged in.

### Task 2 — Register R1 and JUMP1 as RADIUS clients and create roles on AAA1

```bash
sudo cp /etc/freeradius/3.0/clients.conf /etc/freeradius/3.0/clients.conf.bak
sudo sh -c 'cat clients-netdevices.conf >> /etc/freeradius/3.0/clients.conf'
openssl rand -base64 24            # one random secret per client; put them in place of CHANGE_ME_LAB_ONLY
sudo nano /etc/freeradius/3.0/mods-config/files/authorize   # paste authorize-netadmins.conf at the top
sudo systemctl stop freeradius && sudo freeradius -X           # debug mode in its own terminal
```

Why per-device secrets: if one router is stolen and its secret extracted, only that client must be re-keyed.

### Task 3 — Configure AAA on R1 step by step

Enter the final config in this order and read each line's comment in [configs/final/R1.cfg](configs/final/R1.cfg):

1. Break-glass user and enable secret **before** `aaa new-model` (otherwise you can lock yourself out).
2. `aaa new-model`, the `radius server AAA1` block and the `aaa group server radius RAD-ADMINS` with
   `ip radius source-interface GigabitEthernet0/1` (so AAA1 always sees 10.10.99.1, the address it knows).
3. Named method lists: `VTY-AUTH` (RADIUS then local), `VTY-AUTHZ`, `VTY-ACCT`, and `CONSOLE` (local only, so a
   console engineer is never blocked by the network).
4. Apply them under `line vty 0 4` with `transport input ssh` and `access-class VTY-FROM-JUMP in`.
5. Apply `USERS-TO-MGMT` inbound on Gi0/0.

Test before you close your current session: open a **second** session from JUMP1 (`ssh neteng1@10.10.99.1`).

### Task 4 — Authentication and authorization tests

From JUMP1 (still without MFA — that comes in task 6):

| Login | Expected prompt | Why |
|---|---|---|
| `ssh neteng1@10.10.99.1` | `R1#` | RADIUS Accept + `shell:priv-lvl=15` |
| `ssh helpdesk1@10.10.99.1` | `R1>`; `configure terminal` rejected | Accept + `priv-lvl=1` |
| `ssh oldadmin@10.10.99.1` | `% Authentication failed` | RADIUS Reject — no fallback to local |
| `ssh breakglass@10.10.99.1` | `% Authentication failed` | RADIUS answered (Reject: unknown user), so `local` is never tried |

In the `freeradius -X` window, find for each request the `Sent Access-Accept` / `Access-Reject` line and the
`Cisco-AVPair` in the reply.

### Task 5 — Accounting and fallback

1. Log in and out as neteng1 and helpdesk1. On AAA1:
   `sudo ls /var/log/freeradius/radacct/10.10.99.1/` and read the `detail-*` file: `Acct-Status-Type = Start`/`Stop`,
   `Acct-Session-Time`, `NAS-IP-Address = 10.10.99.1`.
2. Note that RADIUS on IOS records **sessions** (exec accounting) but not individual commands — per-command
   accounting needs TACACS+. Here `archive log config` + `logging host 10.10.99.10` fill that gap.
3. Stop the server (`Ctrl+C` on `freeradius -X`). From JUMP1, `ssh breakglass@10.10.99.1` now **succeeds** after
   about 9 seconds (3 s timeout × 3 attempts), and `ssh neteng1@…` fails. On R1, `show aaa servers` shows the server
   `DEAD` or with increasing timeouts. Start the server again.

### Task 6 — MFA on the jump host

```bash
# JUMP1
sudo apt install -y libpam-radius-auth libpam-google-authenticator
sudo install -m 600 -o root pam_radius_auth.conf /etc/pam_radius_auth.conf      # real secret inside
sudo groupadd netadmins
sudo adduser --disabled-password --gecos "" neteng1 && sudo usermod -aG netadmins neteng1
sudo -iu neteng1 google-authenticator -t -d -f -r 3 -R 30 -w 3                  # note the key
sudo cp jump1-sshd-mfa.conf /etc/ssh/sshd_config.d/60-jump-mfa.conf
sudo cp /etc/pam.d/sshd /etc/pam.d/sshd.bak   # then edit as in jump1-pam-sshd.snippet
sudo sshd -t && sudo systemctl reload ssh
# WS1
ssh-keygen -t ed25519 -f ~/.ssh/jump1_ed25519        # protect it with a passphrase
ssh-copy-id -i ~/.ssh/jump1_ed25519.pub neteng1@10.10.99.20   # do this BEFORE enabling AuthenticationMethods
```

The local account has no password (`--disabled-password`); the password is checked only by RADIUS, so disabling
the user on AAA1 disables both the router and the jump host login.

Login test from WS1: `ssh -i ~/.ssh/jump1_ed25519 neteng1@10.10.99.20` → key accepted → `Password:` (RADIUS) →
`Verification code:` (TOTP, `oathtool --totp -b "$TOTPKEY"`). Then `ssh neteng1@10.10.99.1` to R1.

### Task 7 — Prove the access path

From WS1: `ssh neteng1@10.10.10.1` and `ssh neteng1@10.10.99.1` must both fail (VTY `access-class`), and
`ping 10.10.99.10` must fail (`USERS-TO-MGMT`). Only `ssh …@10.10.99.20` works. `show ip access-lists` counts the
hits.

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| RADIUS server state | `show aaa servers` | `State: current UP`, auth/acct request and response counters increase |
| Method lists applied | `show running-config \| section line vty` | VTY uses VTY-AUTH, VTY-AUTHZ, VTY-ACCT, SSH only |
| Role from RADIUS | `show privilege` after login | neteng1 = 15, helpdesk1 = 1 |
| Session list | `show users` | Who is connected, from 10.10.99.20 only |
| Accounting | `detail-*` file on AAA1 | Start/Stop with session time for each login |
| Fallback | server stopped → breakglass works, neteng1 fails | Local is used only when RADIUS is silent |
| Path control | `show ip access-lists` | Deny counters increase for WS1 attempts |
| MFA | `ssh -v neteng1@10.10.99.20` | `Authenticated using "publickey" with partial success`, then keyboard-interactive |

### Success criteria (measurable)

- [ ] 4/4 login tests in task 4 give the expected prompt.
- [ ] At least 2 Start and 2 Stop records in `detail-*` with non-zero `Acct-Session-Time` for the Stop records.
- [ ] Break-glass login succeeds **only** while the RADIUS server is stopped.
- [ ] 0 successful SSH sessions to R1 from 10.10.10.0/24; `show users` shows only 10.10.99.20.
- [ ] JUMP1 login fails if any one of the three factors is missing (no key, wrong password, wrong code).
- [ ] All five faults in section 11 diagnosed with the named evidence.

## 10. Expected Output

Representative output (counters, IDs and times will differ):

```text
R1# show aaa servers
RADIUS: id 1, priority 1, host 10.10.99.10, auth-port 1812, acct-port 1813, hostname AAA1
     State: current UP, duration 1840s, previous duration 0s
     Dead: total time 0s, count 0
     Platform State from SMD: current UP, duration 1840s, previous duration 0s
     ...
     Authen: request 6, timeouts 0, failover 0, retransmission 0
             Response: accept 4, reject 2, challenge 0
     Account: request 8, timeouts 0, failover 0, retransmission 0
             Request: start 4, interim 0, stop 4
             Response: start 4, interim 0, stop 4
```

```text
(0) Received Access-Request Id 12 from 10.10.99.1:1645 to 10.10.99.10:1812 length 87
(0)   User-Name = "helpdesk1"
(0)   NAS-IP-Address = 10.10.99.1
(0)   NAS-Port-Type = Virtual
(0)   Calling-Station-Id = "10.10.99.20"
...
(0) Sent Access-Accept Id 12 from 10.10.99.10:1812 to 10.10.99.1:1645 length 0
(0)   Service-Type = NAS-Prompt-User
(0)   Cisco-AVPair = "shell:priv-lvl=1"
(0)   Reply-Message = "helpdesk1: help-desk role (priv 1)"
```

```text
helpdesk1@R1 session from JUMP1:
R1>show privilege
Current privilege level is 1
R1>configure terminal
                ^
% Invalid input detected at '^' marker.
```

```text
# /var/log/freeradius/radacct/10.10.99.1/detail-20261229 (excerpt)
        User-Name = "neteng1"
        Acct-Status-Type = Stop
        Acct-Session-Time = 212
        NAS-IP-Address = 10.10.99.1
        Calling-Station-Id = "10.10.99.20"
```

## 11. Troubleshooting Scenarios

Inject one fault at a time (instructor or lab partner), restore the final config between faults.

| # | Injected fault (how to break it) | Symptom |
|---|---|---|
| F1 | R1: `radius server AAA1` → `key` with a different value | neteng1 cannot log in; after ~9 s breakglass **can** |
| F2 | R1: under `aaa group server radius RAD-ADMINS` set `ip radius source-interface GigabitEthernet0/0` | Every RADIUS user fails; `freeradius -X` shows nothing useful for R1 |
| F3 | R1: `no aaa authorization exec VTY-AUTHZ group RAD-ADMINS local` | neteng1 logs in but lands at `R1>` |
| F4 | R1: `ip access-list standard VTY-FROM-JUMP` → replace host with `10.10.99.21` | `Connection closed by 10.10.99.1` before any password prompt |
| F5 | JUMP1: `sudo timedatectl set-ntp false; sudo date -s '+3 min'` | Key and password accepted, `Verification code` always rejected |

<details><summary>Answer key</summary>

**F1 — shared secret mismatch.** Diagnose: `debug radius authentication` on R1 shows the request sent and the reply
discarded as invalid (bad response authenticator), then retransmissions; `freeradius -X` shows
`WARNING: Unprintable characters in the password. Double-check the shared secret on the server and the NAS!`.
Root cause: the shared secret is used both to hide `User-Password` and to sign the response; with different values
the server sees a garbled password and R1 cannot validate the reply, so R1 treats the server as silent and **falls
back to local**. Fix: same secret on both sides. Lesson: a secret mismatch can quietly turn a RADIUS outage into
"only break-glass works" — monitor `show aaa servers` timeouts.

**F2 — wrong source interface.** Diagnose: `freeradius -X` prints `Ignoring request to auth address * port 1812
bound to server default from unknown client 10.10.10.1`. Root cause: RADIUS clients are identified by source IP;
10.10.10.1 is not in `clients.conf`. Fix: source-interface Gi0/1 (10.10.99.1). Lesson: always pin the source
interface on multi-interface devices.

**F3 — authorization missing.** Diagnose: `show privilege` = 1 for neteng1; `debug aaa authorization` shows no
exec authorization request; the AVPair is in the Accept but nothing asks for it. Root cause: authentication and
authorization are separate AAA functions; without `aaa authorization exec` (and the line command) IOS does not
apply `shell:priv-lvl`. Fix: restore the method list and `authorization exec VTY-AUTHZ` under the VTY lines.

**F4 — access-class wrong host.** Diagnose: `show ip access-lists VTY-FROM-JUMP` shows the `deny any log` counter
rising; `show logging` shows `%SEC-6-IPACCESSLOGNP` or `%SEC-6-IPACCESSLOGS` lines for 10.10.99.20. No RADIUS
packet is sent at all (nothing in `freeradius -X`), which tells you the problem is before AAA. Fix: permit
10.10.99.20.

**F5 — TOTP clock skew.** Diagnose: `journalctl -u ssh` shows `Invalid verification code` from
`pam_google_authenticator`; `date` on WS1 and JUMP1 differ by minutes; RADIUS shows an Access-Accept for the same
attempt (so factor 2 passed). Root cause: TOTP codes are valid for 30-second windows (`-w 3` allows ±1 step).
Fix: `sudo timedatectl set-ntp true`. Lesson: NTP is part of the authentication system.

</details>

## 12. Final Solution

R1 authenticates VTY logins against AAA1 (`group RAD-ADMINS local`), applies the RADIUS-supplied privilege level,
sends exec start/stop accounting, logs configuration changes to syslog, accepts SSH only from JUMP1 and keeps a
local break-glass account for RADIUS outages. Users on 10.10.10.0/24 reach the management network only on TCP 22
to JUMP1, where login requires an SSH key, a RADIUS-checked password and a TOTP code. Final files:
[configs/final/R1.cfg](configs/final/R1.cfg) and the AAA1/JUMP1 files in [configs/](configs/).

## 13. Lessons Learned

- AAA is three independent switches: you can authenticate perfectly and still authorize nothing (F3).
- Fallback to `local` happens only when the server does **not answer** — a Reject is final. Treat the break-glass
  account like a fire extinguisher: long secret, sealed envelope or vault, alert on every use.
- RADIUS identifies clients by source IP and protects only the password attribute; the rest of the packet (user
  name, attributes) is readable on the wire — keep RADIUS on a management network.
- RADIUS on IOS gives session accounting; command-by-command accounting needs TACACS+ or config logging.
- A jump host concentrates MFA, logging and patching on one hardened system instead of every device.

## 14. Cleanup and Reset

1. R1: `write erase`, `reload`, then paste [configs/initial/R1.cfg](configs/initial/R1.cfg) if you repeat the lab.
2. AAA1: restore `clients.conf.bak`, remove the three users from `authorize`, `sudo systemctl restart freeradius`.
   Keep AAA1 if you continue with Lab 01-09.
3. JUMP1: delete `/etc/ssh/sshd_config.d/60-jump-mfa.conf`, restore `/etc/pam.d/sshd.bak`, remove
   `/etc/pam_radius_auth.conf`, `sudo deluser --remove-home neteng1`, `sudo timedatectl set-ntp true`.
4. WS1: remove `~/.ssh/jump1_ed25519*`. Or revert all VMs to their pre-lab snapshots and delete the emulator project.
