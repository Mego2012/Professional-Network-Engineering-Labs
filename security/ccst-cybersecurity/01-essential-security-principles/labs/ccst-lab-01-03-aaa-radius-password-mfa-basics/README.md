# Lab 01-03 — AAA Basics: FreeRADIUS, Password Policy and TOTP MFA

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-01-03-aaa-radius-password-mfa-basics` |
| Track / Module | Security — CCST Cybersecurity — [01 Essential Security Principles](../../README.md) |
| Level | 1 Fundamentals — each AAA element, RADIUS, MFA and a password policy, one at a time |
| Difficulty | Beginner |
| Estimated time | 150 minutes |
| Platforms | VirtualBox, Hyper-V, KVM, VMware Workstation (GNS3 optional) |
| Requirements | Ubuntu Server 24.04 + FreeRADIUS 3.2, Ubuntu Desktop/Kali with freeradius-utils and oathtool — all free |
| Exam mapping | CCST Cybersecurity 100-160 — 1.3 |
| Validation status | Static review — not executed end to end; file paths follow the Ubuntu 24.04 FreeRADIUS 3.0 package layout |

## 1. Objective

- Show **authentication**, **authorization** and **accounting** as three separate, observable events.
- Install a **RADIUS** server (FreeRADIUS), register a RADIUS client with a shared secret, and read Access-Accept,
  Access-Reject and Accounting-Request packets in debug output.
- Enforce a **password policy**: minimum length, dictionary check, history, ageing and account lockout.
- Turn on **multifactor authentication (MFA)** for SSH: password (know) + TOTP code (have).

## 2. Scenario

A small company runs every login with shared local accounts and no logging. The auditor's report says: "No central
authentication, no record of who did what, weak passwords, no MFA." You will build the first piece of the fix on a
single Linux server: a RADIUS service that network devices will use later (Lab 01-06), a password policy and
MFA for the server's own administrators, and evidence for each AAA element.

> **Legal and ethics:** the failed-login and lockout tests target only your lab server. Password guessing against
> accounts you do not own is illegal. Lab passwords are throwaway values; the placeholder `CHANGE_ME_LAB_ONLY` in
> the files must be replaced by a lab-only value of your choice and never reused anywhere real.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| AAA1 | FreeRADIUS server, SSH target | Ubuntu Server 24.04 LTS (`freeradius`, `libpam-pwquality`, `libpam-google-authenticator`) | 1 |
| WS1 | Admin workstation, RADIUS test client | Ubuntu Desktop 24.04 or Kali (`freeradius-utils`, `oathtool`, `openssh-client`) | 1 |
| LAB-MGMT | Isolated management network | VirtualBox internal network `labmgmt` | 1 |

All free. A phone with an authenticator app is optional; `oathtool` on WS1 generates the same codes.

## 4. Topology

```mermaid
flowchart LR
    WS1["WS1<br/>eth0 10.10.99.21/24<br/>radtest / radclient / ssh"] -- port2 --- M["LAB-MGMT<br/>10.10.99.0/24"]
    M -- port1 --- AAA1["AAA1<br/>eth0 10.10.99.10/24<br/>FreeRADIUS UDP 1812/1813<br/>sshd + PAM"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| AAA1 | eth0 | 10.10.99.10/24 | RADIUS server, SSH |
| WS1 | eth0 | 10.10.99.21/24 | RADIUS client `lab-ws1`, admin workstation |

## 6. VLAN Table

Not applicable — single management network; RADIUS for network devices follows in Lab 01-06, and 802.1X with RADIUS-assigned VLANs in Module 02 (Labs 02-08 and 02-09).

## 7. Configuration Files

- [configs/clients.conf.snippet](configs/clients.conf.snippet) — RADIUS client definition with shared secret.
- [configs/authorize-users.conf](configs/authorize-users.conf) — users with different authorization attributes and a
  disabled account.
- [configs/pwquality.conf](configs/pwquality.conf), [configs/faillock.conf](configs/faillock.conf),
  [configs/pam-common-auth.snippet](configs/pam-common-auth.snippet) — password policy and lockout.
- [configs/sshd-mfa.conf](configs/sshd-mfa.conf), [configs/pam-sshd-mfa.snippet](configs/pam-sshd-mfa.snippet) —
  SSH with password + TOTP.

## 8. Implementation Steps

### Task 1 — Install and start FreeRADIUS

```bash
sudo apt update && sudo apt install -y freeradius freeradius-utils
sudo systemctl stop freeradius            # we will run it in debug mode first
```

### Task 2 — Add a RADIUS client and users (authentication + authorization)

1. Append `configs/clients.conf.snippet` to `/etc/freeradius/3.0/clients.conf`; set the secret to your lab value.
2. Insert `configs/authorize-users.conf` at the top of `/etc/freeradius/3.0/mods-config/files/authorize`, with your
   lab passwords.
3. Start in debug mode in one terminal: `sudo freeradius -X` (wait for `Ready to process requests`).

### Task 3 — Test authentication and authorization from WS1

```bash
sudo apt install -y freeradius-utils
read -rs RADSECRET; export RADSECRET      # type the shared secret, not shown on screen
read -rs ALICEPW                          # alice's lab password
radtest alice "$ALICEPW" 10.10.99.10 0 "$RADSECRET"
radtest bob wrong-password 10.10.99.10 0 "$RADSECRET"
radtest contractor1 anything 10.10.99.10 0 "$RADSECRET"
```

For each request, note in the `freeradius -X` output which module authenticated the user and which reply
attributes (`Service-Type`) were returned — those attributes are the **authorization** decision a switch or VPN
would enforce.

### Task 4 — Accounting

```bash
cat <<EOF | radclient -x 10.10.99.10:1813 acct "$RADSECRET"
User-Name = "alice"
Acct-Status-Type = Start
Acct-Session-Id = "lab-0001"
NAS-IP-Address = 10.10.99.21
EOF
```

Send a matching `Acct-Status-Type = Stop` with `Acct-Session-Time = 300`. On AAA1, read
`/var/log/freeradius/radacct/10.10.99.21/detail-*`.

### Task 5 — Run FreeRADIUS as a service and capture RADIUS on the wire

```bash
# Ctrl+C the debug instance, then:
sudo systemctl enable --now freeradius
sudo tcpdump -ni eth0 -vv udp port 1812 or udp port 1813    # on AAA1, while WS1 repeats Task 3
```

Observe that the `User-Password` attribute is obscured but the user name and other attributes are readable — the
known RADIUS limitation compared with TACACS+.

### Task 6 — Password policy

```bash
sudo apt install -y libpam-pwquality
sudo cp configs/pwquality.conf /etc/security/pwquality.conf
sudo cp configs/faillock.conf /etc/security/faillock.conf
# edit /etc/pam.d/common-auth, common-account and common-password as in configs/pam-common-auth.snippet
sudo adduser --gecos "" carol
sudo chage -M 90 -m 1 -W 14 carol
```

Test as carol: `passwd` with `summer2026` (rejected: too short / dictionary), with `carol-password-1234` (rejected:
contains user name), then with a long passphrase (accepted). Then from WS1 try `ssh carol@10.10.99.10` with a wrong
password five times.

### Task 7 — MFA for SSH (password + TOTP)

```bash
sudo apt install -y libpam-google-authenticator
sudo -iu carol google-authenticator -t -d -f -r 3 -R 30 -w 3   # note the secret key and scratch codes
sudo cp configs/sshd-mfa.conf /etc/ssh/sshd_config.d/60-mfa.conf
# add the pam_google_authenticator line from configs/pam-sshd-mfa.snippet to /etc/pam.d/sshd
sudo sshd -t && sudo systemctl reload ssh
```

On WS1, generate the current code without a phone: `read -rs TOTPKEY; oathtool --totp -b "$TOTPKEY"`, then
`ssh carol@10.10.99.10` and answer `Password:` and `Verification code:`.

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| Authentication success | `radtest alice …` | `Received Access-Accept` |
| Authentication failure | `radtest bob wrong-password …` | `Received Access-Reject` |
| Authorization | Reply attributes in radtest output | alice `Service-Type = Administrative-User`, bob `Login-User` |
| Accounting | `sudo cat /var/log/freeradius/radacct/10.10.99.21/detail-*` | Start/Stop records with session time |
| Listening ports | `sudo ss -ulpn \| grep freeradius` | UDP 1812 and 1813 |
| Password policy | `passwd` as carol | Short/dictionary/user-name passwords rejected |
| Lockout | `sudo faillock --user carol` | 5 failures recorded; login refused until `unlock_time` |
| Ageing | `sudo chage -l carol` | Maximum 90 days, warning 14 |
| MFA | `ssh carol@10.10.99.10` | Prompts for `Password:` then `Verification code:`; wrong code denied |

## 10. Expected Output

```text
$ radtest alice "$ALICEPW" 10.10.99.10 0 "$RADSECRET"
Sent Access-Request Id 21 from 0.0.0.0:41750 to 10.10.99.10:1812 length 75
        User-Name = "alice"
        User-Password = "********"
        NAS-IP-Address = 10.10.99.21
        NAS-Port = 0
Received Access-Accept Id 21 from 10.10.99.10:1812 to 10.10.99.21:41750 length 73
        Service-Type = Administrative-User
        Reply-Message = "Welcome alice - administrator role"
```

(radtest prints the password you typed; it is masked above.)

```text
$ sudo faillock --user carol
carol:
When                Type  Source                                           Valid
2026-12-14 10:02:11 RHOST 10.10.99.21                                          V
2026-12-14 10:02:15 RHOST 10.10.99.21                                          V
...
```

```text
$ ssh carol@10.10.99.10
(carol@10.10.99.10) Password:
(carol@10.10.99.10) Verification code:
Welcome to Ubuntu 24.04 LTS
```

## 11. Troubleshooting Scenarios

**Fault 1 — "Ignoring request to auth address * port 1812 … from unknown client 10.10.99.21".** Break it: change
the client `ipaddr` to `10.10.99.12`. Symptom: radtest times out with "No reply from server". Diagnose:
`sudo freeradius -X`. Root cause: the RADIUS server only answers configured clients. Fix: correct `ipaddr`.

**Fault 2 — Every user gets Access-Reject.** Break it: use a different shared secret in radtest. Symptom: the
debug output shows a password mismatch for users whose password is correct. Root cause: the shared secret is used
to hide the password; a mismatch garbles it. Fix: same secret on both sides.

**Fault 3 — TOTP code always rejected.** Break it: `sudo timedatectl set-ntp false; sudo date -s '+5 min'` on
AAA1. Diagnose: compare `date` on WS1 and AAA1. Root cause: TOTP depends on synchronised clocks (30-second steps).
Fix: `sudo timedatectl set-ntp true` (or set the correct time). Lesson: time sync is a security dependency.

**Fault 4 — Locked out of sudo too.** If you edited `common-auth` wrongly, `sudo` may fail. Use the root console
you kept open, restore the backup of `/etc/pam.d/common-auth`, and test with `pamtester` or a second session before
closing the console.

## 12. Final Solution

AAA1 runs FreeRADIUS on UDP 1812/1813 with one registered client, users with different authorization attributes, a
disabled account and accounting records. Local logins are protected by a length-based password policy with
dictionary and user-name checks, history, ageing and a five-failure lockout. SSH requires password + TOTP. All
configuration is in [configs/](configs/).

## 13. Lessons Learned

- Authentication answers *who*, authorization answers *what*, accounting answers *what happened* — each produced
  different evidence in this lab.
- RADIUS clients must be registered and share a secret with the server; only the password attribute is hidden.
- Long passphrases plus a blocklist beat complex short passwords; lockout slows online guessing.
- MFA needs different factor types; TOTP depends on correct time.

## 14. Cleanup and Reset

- `sudo systemctl disable --now freeradius` if you do not continue with Lab 01-06 (which reuses AAA1).
- Remove the lab users: `sudo deluser --remove-home carol`; delete alice/bob/contractor1 from `authorize`.
- Restore the PAM files from your backups and delete `/etc/ssh/sshd_config.d/60-mfa.conf`; `sudo systemctl reload ssh`.
- `sudo faillock --user carol --reset`; or revert both VMs to their pre-lab snapshots.
