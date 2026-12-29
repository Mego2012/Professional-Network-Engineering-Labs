# Lab 04-01 — Host Hardening Baselines with Benchmarks, SELinux, Group Policy and Application Control

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-04-01-host-hardening-baselines` |
| Track / Module | Security — CompTIA Security+ — [04 Security Operations](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 150 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation |
| Requirements | Ubuntu Server 24.04 (OpenSSH, auditd, chrony, ClamAV, OpenSCAP), Rocky Linux 9 (SELinux, fapolicyd), Windows Server 2022/2025 evaluation and Windows 11 Enterprise evaluation, Python 3 — all free or free evaluation |
| Exam mapping | CompTIA Security+ SY0-801 — 4.1.b, 4.1.c, 4.1.d, 4.1.h, 4.1.l, 4.1.q, 4.4.c, 4.4.d |
| Validation status | Static review of the VM procedure. `scripts/baseline_check.py` was run against `configs/initial` and `configs/final`, and ClamAV 1.5.5 was run with a local hash signature against the EICAR test file while writing the lab; that output is real. OpenSCAP, SELinux, systemd, GPO and AppLocker output is representative |

## 1. Objective

- Measure a Linux host against a **benchmark** with an agentless check and with **OpenSCAP (SCAP)**, then
  **harden** SSH, kernel parameters and services until it passes (4.1.c, 4.4.c, 4.4.d).
- Apply **access controls**: SSH limited to a group, `sudo` least privilege, file permissions (4.1.b).
- Keep **SELinux enforcing** while a web service runs on a non-standard port and content directory (4.1.q).
- Push a Windows security baseline with **Group Policy** and start **AppLocker** in audit mode; add a Linux
  **allow list** with fapolicyd (4.1.q, 4.1.h).
- Run an untrusted tool inside a **systemd sandbox** (4.1.d).
- Prove that **antivirus** detects the EICAR test file (4.1.l, 4.4.c).

## 2. Scenario

An audit found that new servers and workstations are deployed "as installed": root can log in over SSH with a
password, telnet and FTP run on a Linux box, SELinux was disabled "because the app did not work", and Windows
clients still answer LLMNR. You are asked to define and apply a minimum baseline, measure it, and show that it
can be checked repeatedly.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Free option |
|---|---|---|---|---|
| FW01 | Router between VLAN 10 and VLAN 110 | Ubuntu Server 24.04 (nftables) | 1 / 1 GB | Yes |
| LNX01 | Linux hardening target | Ubuntu Server 24.04 LTS | 1 / 2 GB | Yes |
| SRV-APP01 | SELinux and fapolicyd target | Rocky Linux 9 (or AlmaLinux 9) | 1 / 2 GB | Yes |
| DC01 | AD DS, DNS, Group Policy for `corp.example.com` | Windows Server 2022/2025 evaluation | 2 / 4 GB | 180-day evaluation |
| CL01 | Windows client | Windows 11 Enterprise evaluation | 2 / 4 GB | 90-day evaluation |

Packages: LNX01 `sudo apt install -y openssh-server auditd chrony clamav openscap-scanner python3`; the SCAP Security
Guide data stream for Ubuntu 24.04 comes from the ComplianceAsCode project release or the `ssg-*` package of your
distribution. SRV-APP01 `sudo dnf install -y httpd policycoreutils-python-utils setroubleshoot-server fapolicyd`.

## 4. Topology

```mermaid
flowchart LR
    subgraph V10["VLAN 10 USERS 10.0.10.0/24"]
      LNX01["LNX01 10.0.10.60<br/>Ubuntu 24.04"]
      CL01["CL01 10.0.10.50<br/>Windows 11"]
    end
    subgraph V110["VLAN 110 SERVERS 10.0.110.0/24"]
      DC01["DC01 10.0.110.10<br/>AD DS · GPO"]
      APP["SRV-APP01 10.0.110.40<br/>Rocky 9 · SELinux · fapolicyd"]
    end
    FW01["FW01<br/>ens4 10.0.10.1 · ens5 10.0.110.1"] --- V10
    FW01 --- V110
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| FW01 | ens4 / ens5 | 10.0.10.1/24 / 10.0.110.1/24 | — | — |
| LNX01 | ens3 | 10.0.10.60/24 | 10.0.10.1 | 10.0.110.10 |
| CL01 | Ethernet0 | 10.0.10.50/24 | 10.0.10.1 | 10.0.110.10 |
| DC01 | Ethernet0 | 10.0.110.10/24 | 10.0.110.1 | 127.0.0.1 |
| SRV-APP01 | ens3 | 10.0.110.40/24 | 10.0.110.1 | 10.0.110.10 |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Members |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | LNX01, CL01 |
| 110 | SERVERS | 10.0.110.0/24 | 10.0.110.1 | DC01, SRV-APP01 |

In a hypervisor each VLAN is one internal network; FW01 has one NIC in each.

## 7. Configuration Files

| File | Where | Purpose |
|---|---|---|
| [configs/initial/sshd_config](configs/initial/sshd_config), [sysctl.conf](configs/initial/sysctl.conf), [services.txt](configs/initial/services.txt) | LNX01 | Insecure starting state (as audited) |
| [configs/final/sshd_config](configs/final/sshd_config), [sysctl.conf](configs/final/sysctl.conf), [services.txt](configs/final/services.txt) | LNX01 | Hardened state |
| [scripts/baseline_check.py](scripts/baseline_check.py) | Any Linux | Agentless baseline check of SSH, sysctl and services |
| [configs/final/labtool-sandbox.service](configs/final/labtool-sandbox.service) | LNX01 | systemd sandbox for an untrusted parser |
| [configs/final/fapolicyd-lab.rules](configs/final/fapolicyd-lab.rules) | SRV-APP01 | Application allow list (execute only trusted code) |
| [scripts/Set-Lab0401Baseline.ps1](scripts/Set-Lab0401Baseline.ps1) | DC01 | Baseline GPO and AppLocker audit policy |

## 8. Implementation Steps

**Task 1 — Measure before you change (4.4.c, 4.4.d)**

1. On LNX01 apply the audited state: copy `configs/initial/sshd_config` over `/etc/ssh/sshd_config` and the
   sysctl file to `/etc/sysctl.d/99-initial.conf`, `sudo sysctl --system`; install and start `telnetd`/`vsftpd`
   only if you want the service findings to be real (otherwise use `configs/initial/services.txt`).
2. Collect the inputs without installing anything extra (agentless style — an auditor could run this over SSH):

   ```bash
   sudo sshd -T > sshd.txt
   sysctl -a 2>/dev/null > sysctl.txt
   systemctl list-units --type=service --state=running --no-legend | awk '{print $1}' > services.txt
   python3 baseline_check.py --sshd sshd.txt --sysctl sysctl.txt --services services.txt
   ```

3. Run a SCAP benchmark scan (XCCDF profile, OVAL checks) and keep the HTML report as the "before" evidence:

   ```bash
   oscap info /usr/share/xml/scap/ssg/content/ssg-ubuntu2404-ds.xml | grep -i profile
   sudo oscap xccdf eval --profile xccdf_org.ssgproject.content_profile_cis_level1_server \
     --results before.xml --report before.html /usr/share/xml/scap/ssg/content/ssg-ubuntu2404-ds.xml
   ```

**Task 2 — Harden LNX01 (4.1.b, 4.1.c)**

1. Accounts and access: `sudo groupadd ssh-users && sudo usermod -aG ssh-users labadmin`; install your SSH public
   key for `labadmin` **before** disabling passwords; `sudo passwd -l root`.
2. SSH: install `configs/final/sshd_config` as `/etc/ssh/sshd_config.d/10-hardening.conf`, check with
   `sudo sshd -t`, keep your current session open, `sudo systemctl reload ssh`, test a **new** login.
3. Kernel: install `configs/final/sysctl.conf` as `/etc/sysctl.d/60-hardening.conf`, `sudo sysctl --system`.
4. Services: `sudo systemctl disable --now cups avahi-daemon vsftpd telnet.socket` (ignore units that do not
   exist); `sudo systemctl enable --now auditd chrony`.
5. Least-privilege sudo: create `/etc/sudoers.d/helpdesk` with `visudo -f` containing
   `%helpdesk ALL=(root) /usr/bin/systemctl restart nginx` — the group may restart one service, nothing else.
6. File permissions: `sudo chmod 600 /etc/ssh/sshd_config.d/10-hardening.conf`, check `/etc/shadow` is `640 root:shadow`.
7. Re-run Task 1 step 2 and the OpenSCAP scan into `after.xml`/`after.html`.

**Task 3 — SELinux on SRV-APP01 without disabling it (4.1.q)**

1. `getenforce` must show `Enforcing`. Configure Apache to listen on **8081** and serve `/srv/www`
   (`Listen 8081`, `DocumentRoot "/srv/www"` and a matching `<Directory>` block); create `/srv/www/index.html`.
2. `sudo systemctl restart httpd` fails. Investigate: `sudo ausearch -m avc -ts recent`, `sudo sealert -a /var/log/audit/audit.log`.
3. Fix the right way:

   ```bash
   sudo semanage port -a -t http_port_t -p tcp 8081
   sudo semanage fcontext -a -t httpd_sys_content_t "/srv/www(/.*)?"
   sudo restorecon -Rv /srv/www
   sudo systemctl restart httpd && curl -s http://10.0.110.40:8081/
   ```

4. Open the port in the host firewall: `sudo firewall-cmd --add-port=8081/tcp --permanent && sudo firewall-cmd --reload`.

**Task 4 — Application allow list on SRV-APP01 (4.1.h)**

1. `sudo systemctl enable --now fapolicyd`. Copy a harmless script to `/tmp/hello.sh` (`echo hello`), `chmod +x`, run it.
2. Install `configs/final/fapolicyd-lab.rules` in `/etc/fapolicyd/rules.d/`, replace the placeholder hash with
   `sha256sum /opt/labtool/parse.py`, then `sudo fagenrules --load`.
3. Run `/tmp/hello.sh` again: `Operation not permitted`; `sudo fapolicyd-cli --list` shows the rule; the deny is in
   the audit log (`ausearch -m fanotify`).

**Task 5 — Windows baseline with Group Policy and AppLocker audit (4.1.q, 4.1.h)**

1. On DC01 create `OU=Workstations` and move CL01 into it.
2. On CL01 (as admin) generate an AppLocker reference policy:
   `Get-AppLockerFileInformation -Directory 'C:\Program Files' -Recurse | New-AppLockerPolicy -RuleType Publisher,Hash -User Everyone -Optimize -Xml | Out-File C:\Lab\applocker.xml`,
   copy it to `C:\Lab\` on DC01.
3. On DC01 run `.\Set-Lab0401Baseline.ps1 -WhatIf` first, then without `-WhatIf`.
4. On CL01: `Set-Service AppIDSvc -StartupType Automatic; Start-Service AppIDSvc` (AppLocker needs the Application
   Identity service), `gpupdate /force`, `gpresult /r /scope computer` lists `SEC-Workstation-Baseline`.
5. Start a program from `C:\Users\Public\` and read **Event Viewer → Applications and Services → Microsoft →
   Windows → AppLocker → EXE and DLL**: event 8003 ("would have been prevented") — audit mode working.

**Task 6 — Sandbox an untrusted tool (4.1.d)**

1. A vendor sent a log parser (`/opt/labtool/parse.py`) you do not fully trust. Create input in
   `/var/lib/labtool/input.log` and install `configs/final/labtool-sandbox.service`.
2. `sudo systemctl daemon-reload && sudo systemctl start labtool-sandbox && journalctl -u labtool-sandbox -n 20`.
3. Score the exposure: `systemd-analyze security labtool-sandbox.service` — compare with `systemd-analyze security ssh.service`.
4. Edit `parse.py` to try `open('/etc/hosts','a')` and `socket.create_connection(('10.0.110.10',53))`: both fail
   inside the sandbox (read-only file system, no network).

**Task 7 — Antivirus test with EICAR (4.1.l)**

1. Create the EICAR test file (harmless, recognised by every AV engine). Building it from two halves keeps it out of
   your shell history as a single string:

   ```bash
   mkdir -p ~/dl && printf '%s%s' 'X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD' '-ANTIVIRUS-TEST-FILE!$H+H*' > ~/dl/invoice.pdf.exe
   sudo freshclam && clamscan -r ~/dl
   ```

2. Without Internet access, use a local hash signature (the way a legacy signature engine works):
   `echo "$(sha256sum ~/dl/invoice.pdf.exe | cut -d' ' -f1):68:Lab.EICAR.Test" > lab.hsb && clamscan -d lab.hsb -r ~/dl`.
3. On CL01 save the same string as `eicar.com` in Downloads; Microsoft Defender quarantines it — check
   `Get-MpThreatDetection`.

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | `baseline_check.py` 20/20 and exit code 0 on LNX01 | Script output |
| 2 | OpenSCAP score improved between `before.html` and `after.html`; remaining failures listed with a reason | Two reports |
| 3 | Root SSH and password SSH refused; key login for `ssh-users` works | `ssh root@10.0.10.60` → `Permission denied (publickey)` |
| 4 | `getenforce` = Enforcing and `curl http://10.0.110.40:8081/` returns the page | Commands |
| 5 | `/tmp/hello.sh` blocked by fapolicyd, `parse.py` allowed | Error message, audit event |
| 6 | `gpresult` shows the baseline GPO; AppLocker event 8003 present; LLMNR policy value 0 | `gpresult /r`, Event Viewer, `reg query` |
| 7 | `systemd-analyze security` exposure for the sandbox is far below `ssh.service`; write and network attempts fail | Command output |
| 8 | EICAR detected by ClamAV and Defender | `FOUND` line, `Get-MpThreatDetection` |

## 10. Expected Output

Real output of the baseline check against the lab's initial and final files (Python 3.12):

```text
$ python3 scripts/baseline_check.py --sshd configs/initial/sshd_config --sysctl configs/initial/sysctl.conf --services configs/initial/services.txt
[FAIL] sshd permitrootlogin = no                        (found: yes)
[FAIL] sshd passwordauthentication = no                 (found: yes)
[PASS] sshd permitemptypasswords = no                   (found: no)
[FAIL] sshd x11forwarding = no                          (found: yes)
[FAIL] sshd maxauthtries <= 4                           (found: 10)
[FAIL] sshd logingracetime <= 60                        (found: 120)
[FAIL] sysctl net.ipv4.ip_forward = 0                   (found: 1)
[FAIL] sysctl net.ipv4.conf.all.accept_redirects = 0    (found: 1)
[FAIL] sysctl net.ipv4.conf.all.send_redirects = 0      (found: 1)
[FAIL] sysctl net.ipv4.conf.all.rp_filter = 1           (found: 0)
[PASS] sysctl kernel.randomize_va_space = 2             (found: 2)
[FAIL] sysctl fs.suid_dumpable = 0                      (found: 1)
[FAIL] service avahi-daemon.service not running         (found: running)
[FAIL] service cups.service not running                 (found: running)
[PASS] service rsh.socket not running                   (found: absent)
[FAIL] service telnet.socket not running                (found: running)
[FAIL] service vsftpd.service not running               (found: running)
[FAIL] service auditd.service running                   (found: absent)
[FAIL] service chrony.service running                   (found: absent)
[PASS] service rsyslog.service running                  (found: running)

4/20 checks passed — compliance score 20%
exit=1

$ python3 scripts/baseline_check.py --sshd configs/final/sshd_config --sysctl configs/final/sysctl.conf --services configs/final/services.txt
...
20/20 checks passed — compliance score 100%
exit=0
```

Real ClamAV output with a local SHA-256 signature (ClamAV 1.5.5):

```text
$ clamscan -d lab.hsb -r dl
dl/invoice.pdf.exe: Lab.EICAR.Test.UNOFFICIAL FOUND
dl/notes.txt: OK

----------- SCAN SUMMARY -----------
Known viruses: 1
Engine version: 1.5.5
Scanned files: 2
Infected files: 1
```

Representative output from the other tools:

```text
$ sudo ausearch -m avc -ts recent | tail -2
type=AVC msg=audit(...): avc:  denied  { name_bind } for  pid=2211 comm="httpd" src=8081
  scontext=system_u:system_r:httpd_t:s0 tcontext=system_u:object_r:unreserved_port_t:s0 tclass=tcp_socket permissive=0

$ systemd-analyze security labtool-sandbox.service | tail -1
→ Overall exposure level for labtool-sandbox.service: 1.6 OK 🙂
$ systemd-analyze security ssh.service | tail -1
→ Overall exposure level for ssh.service: 9.6 UNSAFE 😨

PS C:\> gpresult /r /scope computer
    Applied Group Policy Objects
    -----------------------------
        SEC-Workstation-Baseline
        Default Domain Policy
```

## 11. Troubleshooting Scenarios

| # | Fault to inject | Symptom |
|---|---|---|
| T1 | Disable password SSH before installing your key | You are locked out of LNX01 after `reload` |
| T2 | `sudo setenforce 0` "to make it work" | Web page loads, but `getenforce` shows Permissive and the audit fails |
| T3 | AppLocker policy linked but Application Identity service stopped on CL01 | No AppLocker events at all |
| T4 | fapolicyd rule hash left as the placeholder | `parse.py` is blocked too |
| T5 | `/etc/sysctl.d/60-hardening.conf` named `60-hardening.txt` | `baseline_check.py` still fails the sysctl checks after reboot |

<details><summary>Answer key</summary>

| # | Diagnosis | Root cause | Fix / lesson |
|---|---|---|---|
| T1 | Hypervisor console login; `sshd -T | grep passwordauth` | Hardening order wrong | Use the console, install the key, keep a session open while testing; change management includes a back-out path |
| T2 | `getenforce`, `sestatus` | SELinux denial hidden instead of fixed | `setenforce 1`, fix port and file labels (`semanage`, `restorecon`) |
| T3 | `Get-Service AppIDSvc` | AppLocker needs Application Identity running | Set the service to Automatic by GPO (System Services) |
| T4 | `fapolicyd-cli --list`, `ausearch -m fanotify` | Hash rule never matches | Insert the real SHA-256; re-run `fagenrules --load`; test allowed and denied cases |
| T5 | `sysctl net.ipv4.ip_forward` shows 1; `ls /etc/sysctl.d` | `systemd-sysctl` reads only `*.conf` | Rename the file; `sysctl --system` |

</details>

## 12. Final Solution

LNX01 ends with key-only SSH restricted to `ssh-users`, root locked, redirects and forwarding off, unneeded services
removed, auditd and chrony running, least-privilege sudo for the help desk, and a passing baseline report plus an
improved OpenSCAP score. SRV-APP01 serves on 8081 with SELinux **enforcing** and only trusted code may execute.
CL01 receives the baseline GPO (LLMNR off, SMBv1 off, SMB signing, script-block logging, Defender real-time on) and
AppLocker in audit mode, ready to switch to enforce after the logs are reviewed. The parser runs in a systemd sandbox,
and both AV engines detect EICAR. Files: [configs/final](configs/final), [scripts](scripts).

## 13. Lessons Learned

- A baseline is only useful if it is **measured**: keep the before/after reports as evidence, and re-run the check
  regularly to catch drift.
- Agentless checks (SSH, WinRM) are quick for audits; agents (later labs) give continuous measurement.
- SELinux and allow-listing feel "in the way" until you read the denial — then the fix is small and specific.
- Application control and AppLocker always start in **audit** mode; enforcing blind breaks business software.
- A sandbox limits damage from code you must run but do not trust; it is not proof that the code is safe.

## 14. Cleanup and Reset

1. LNX01: remove `/etc/ssh/sshd_config.d/10-hardening.conf`, `/etc/sysctl.d/60-hardening.conf`,
   `/etc/sudoers.d/helpdesk`, `labtool-sandbox.service` and `~/dl/`, or revert to the clean VM checkpoint.
2. SRV-APP01: `sudo semanage port -d -t http_port_t -p tcp 8081`, `sudo semanage fcontext -d "/srv/www(/.*)?"`,
   remove `/etc/fapolicyd/rules.d/30-lab.rules` and run `sudo fagenrules --load`, or revert the checkpoint.
3. DC01: `Remove-GPO -Name SEC-Workstation-Baseline`; on CL01 `gpupdate /force` and delete `C:\Lab` and the EICAR
   file record (`Remove-MpThreat`).
4. Delete `before.*`/`after.*` reports after you have used them for later labs.
