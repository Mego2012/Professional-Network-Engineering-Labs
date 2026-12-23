# Lab 03-05 — Privilege Escalation Paths, Hardening Verification and Controlled Patch Remediation

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-03-05-privilege-escalation-and-patch-remediation` |
| Track / Module | Security — CCST Cybersecurity — [03 Endpoint Security Concepts](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | Hyper-V, VMware Workstation, VirtualBox (GNS3 with QEMU templates optional) |
| Requirements | Windows 11 Enterprise evaluation, Ubuntu Server 24.04 LTS, Lynis (Ubuntu archive), temporary NAT; not CML-Free compatible |
| Exam mapping | CCST Cybersecurity 100-160 — 3.1, 3.3, 3.4 |
| Validation status | Static review — scripts and commands not executed in a live lab |

> **Legal and ethics note:** privilege escalation is demonstrated **only** on lab VMs that you
> misconfigure yourself with the setup scripts. Running escalation techniques on systems you do
> not own or are not explicitly authorised in writing to test is a criminal offence in most
> jurisdictions. Take a checkpoint before you start.

## 1. Objective

- Enumerate privilege-escalation paths as a low-privileged user on Linux and Windows using read-only scripts and built-in commands.
- Demonstrate one vertical escalation on the lab Linux VM to understand the impact, then explain the others without exploiting them.
- Remediate every path following least privilege, and verify with a second enumeration.
- Measure hardening before and after with Lynis (a standards-based audit) and record the change in a change record.
- Release a held package, apply the update, and practise a driver update and rollback on Windows with a defined back-out plan.

## 2. Scenario

A penetration-test report for *Example Dental Group* says: "A standard user on the practice
server and on a reception laptop could obtain administrative rights in under ten minutes."
Management wants the findings reproduced in the lab image used to build those systems, fixed,
and the fix proven, with every change recorded so it can be replayed on production in a
maintenance window.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| CL01 | Windows endpoint (planted misconfigurations) | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LNX01 | Linux server (planted misconfigurations) | Ubuntu Server 24.04 LTS | 1 / 2 GB | 1 |
| LAB-NET | Isolated virtual switch | Hyper-V private switch / VirtualBox internal network | — | 1 |

Checkpoints: `pre-03-05` (before setup) and `planted` (after the setup scripts).

## 4. Topology

```mermaid
flowchart LR
    CL01["CL01 Windows 11<br/>10.0.10.21/24<br/>user: student (standard)"] --- NET(("LAB-NET<br/>10.0.10.0/24"))
    LNX01["LNX01 Ubuntu 24.04<br/>10.0.10.31/24<br/>user: intern (standard)"] --- NET
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| CL01 | Ethernet | 10.0.10.21/24 | Windows endpoint |
| LNX01 | ens3 | 10.0.10.31/24 | Linux server |

## 6. VLAN Table

Not applicable — one isolated untagged segment.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/setup-linux-misconfig.sh](scripts/setup-linux-misconfig.sh) | LNX01 (root) | Plants sudo rule, writable root cron script, SUID copy, held package (`--undo`) |
| [scripts/find-linux-privesc.sh](scripts/find-linux-privesc.sh) | LNX01 | Read-only enumeration |
| [scripts/remediate-linux.sh](scripts/remediate-linux.sh) | LNX01 (root) | Fixes as described in the change record |
| [scripts/Set-LabWindowsMisconfig.ps1](scripts/Set-LabWindowsMisconfig.ps1) | CL01 (admin) | Plants unquoted service path, AlwaysInstallElevated, extra admin (`-Undo`, `-WhatIf`) |
| [scripts/Find-LabWindowsPrivEsc.ps1](scripts/Find-LabWindowsPrivEsc.ps1) | CL01 (standard user) | Read-only enumeration |

## 8. Implementation Steps

**Task 1 — Plant the findings (admin)**

1. LNX01: `sudo bash scripts/setup-linux-misconfig.sh`; set a lab password for `intern` (`sudo passwd intern`).
2. CL01 (elevated): `.\Set-LabWindowsMisconfig.ps1 -WhatIf`, then run it. Make sure your daily account `student` is a **standard** user (`Get-LocalGroupMember Administrators`); create one if needed.
3. Take the `planted` checkpoint.

**Task 2 — Baseline hardening score (3.3)**

1. LNX01: `sudo apt install -y lynis` then `sudo lynis audit system --quick | tee ~/lynis-before.txt`. Record the *Hardening index* and three warnings (`grep -E "warning\[|Hardening index" /var/log/lynis-report.dat`).
2. CL01: export current local security policy for comparison: `secedit /export /cfg C:\LabReports\secpol-before.inf` (elevated).

**Task 3 — Enumerate as a standard user (3.1)**

1. LNX01 as `intern` (`ssh intern@10.0.10.31`): `bash find-linux-privesc.sh | tee ~/enum-before.txt`. Note: `sudo -l` shows `(root) NOPASSWD: /usr/bin/find`; cron runs `/usr/local/bin/lab-backup.sh` as root with mode `-rwxrwxrwx`; `/usr/local/bin/lab-find-copy` is SUID and *NOT FROM A PACKAGE*; `curl` is held.
2. CL01 as `student`: `.\Find-LabWindowsPrivEsc.ps1 | Tee-Object $env:USERPROFILE\privesc-before.txt`. Note the unquoted `LabUpdaterSvc` path with `C:\Lab Apps` writable by Users, `AlwaysInstallElevated = 1` in both hives, and `helpdesk` in Administrators.
3. For each finding write: path, why it allows escalation, who can abuse it, severity.

**Task 4 — Demonstrate one escalation (LNX01 only, 3.1)**

1. As `intern`: `sudo find /etc/hostname -exec /bin/sh -p \; -quit` then `id` → `uid=0(root)`. Type `exit` immediately.
2. Explain (do not perform) why the writable cron script and the SUID copy give the same result, and why on Windows a program named `C:\Lab Apps\Updater.exe` would run as LocalSystem when the service starts (Windows tries `C:\Lab.exe`, then `C:\Lab Apps\Updater.exe`, … for an unquoted path).
3. Check what the system recorded: `sudo grep "intern : .*COMMAND=/usr/bin/find" /var/log/auth.log`. The escalation is visible in logs — link this to lab 03-04.

**Task 5 — Remediate (change record, 3.1 + 3.3)**

1. Write a change record (ID `CHG-0305-01`): description, risk, implementation steps, back-out plan (revert checkpoint / `--undo`), verification, approver.
2. LNX01: `sudo bash scripts/remediate-linux.sh`. If the intern genuinely needs to run a backup, grant a root-owned wrapper (`/usr/local/sbin/run-backup`, mode 755) in sudoers instead of a general-purpose tool.
3. CL01 (elevated):
   ```powershell
   sc.exe config LabUpdaterSvc binPath= "\"C:\Lab Apps\Updater Service\updater.exe\""
   icacls 'C:\Lab Apps' /remove:g 'BUILTIN\Users'
   icacls 'C:\Lab Apps' /grant 'BUILTIN\Users:(OI)(CI)RX'
   Set-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Installer' -Name AlwaysInstallElevated -Value 0
   Set-ItemProperty 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\Installer' -Name AlwaysInstallElevated -Value 0
   Remove-LocalGroupMember -Group Administrators -Member helpdesk
   ```
   (`sc.exe` requires the space after `binPath=`.) Configuration management: record each setting as the new baseline value so drift can be detected later.

**Task 6 — Patching, held package and driver rollback (3.4)**

1. LNX01: confirm `apt-mark showhold` is empty and `apt list --upgradable` no longer lists `curl`; `grep curl /var/log/apt/history.log | tail -2` shows the upgrade. Run `sudo apt full-upgrade -y` and reboot if `/var/run/reboot-required` exists.
2. CL01 driver drill (change `CHG-0305-02`): `pnputil /enum-drivers` and record the network adapter's driver (*Original Name*, version). In Device Manager → adapter → *Driver* → **Update Driver → Browse my computer → Let me pick** → choose a different compatible driver if one is listed (on Hyper-V/VMware/VirtualBox the list is short; if only one exists, document the steps instead). Then **Roll Back Driver** and confirm the original version returns: `Get-PnpDevice -Class Net | Get-PnpDeviceProperty -KeyName DEVPKEY_Device_DriverVersion`.
3. Firmware: write the procedure for a physical laptop (vendor advisory, AC power, suspend BitLocker with `Suspend-BitLocker -MountPoint C: -RebootCount 1`, update, verify `Win32_BIOS` version, resume protection).
4. Install any pending Windows updates and record the KB numbers in the change record.

**Task 7 — Verify (3.1, 3.3, 3.4)**

1. Re-run both enumeration scripts as the standard users (`*-after.txt`); nothing from task 3 may remain.
2. `sudo lynis audit system --quick | tee ~/lynis-after.txt`; compare hardening indexes and explain the change.
3. Close the change records with evidence (before/after files).

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| No sudo abuse | `sudo -l -n` as intern | No NOPASSWD rule (3.1) |
| Cron script safe | `stat -c '%A %U' /usr/local/bin/lab-backup.sh` | `-rwxr-xr-x root` (3.1) |
| No stray SUID | `find-linux-privesc.sh` SUID section | All SUID files from packages (3.1) |
| Windows paths | `Find-LabWindowsPrivEsc.ps1` | No unquoted writable path, AIE = 0, admins only approved (3.1) |
| Standard measured | Lynis hardening index before/after | Improvement measured against a standard (3.3) |
| Patch | `apt-mark showhold` empty; `history.log` | Held package released and updated (3.4) |
| Driver | Driver version before/after rollback | Rollback path works (3.4) |

## 10. Expected Output

Representative output:

```text
intern@lnx01:~$ sudo -l -n
User intern may run the following commands on lnx01:
    (root) NOPASSWD: /usr/bin/find

== SUID/SGID files outside the usual package locations ==
  /usr/bin/passwd                               package
  /usr/local/bin/lab-find-copy                  NOT FROM A PACKAGE

intern@lnx01:~$ sudo find /etc/hostname -exec /bin/sh -p \; -quit
# id
uid=0(root) gid=0(root) groups=0(root)

PS> .\Find-LabWindowsPrivEsc.ps1
== Services with unquoted paths that contain spaces ==
Name      : LabUpdaterSvc
StartMode : Manual
RunAs     : LocalSystem
Path      : C:\Lab Apps\Updater Service\updater.exe
  WRITABLE by non-admins: C:\Lab Apps (BUILTIN\Users)

lynis before:  Hardening index : 61 [############        ]
lynis after:   Hardening index : 64 [#############       ]
```

Lynis values depend on the image; the point is the direction of change and which warnings disappeared.

## 11. Troubleshooting Scenarios

**Fault A — `sc.exe config` reports "[SC] OpenService FAILED 5: Access is denied"** — the prompt is not elevated. Re-run as administrator.

**Fault B — after remediation the cron job fails** — `grep CRON /var/log/syslog` shows errors because the script was made non-executable (`chmod 644`). Use `755` (root-owned, executable, not writable by others).

**Fault C — `visudo -c` fails after editing a sudoers file** — a syntax error blocks all sudo use. Use the VM console with `pkexec` or recovery mode; always edit sudoers with `visudo -f`.

**Fault D — Roll Back Driver is greyed out** — no previous driver package is stored for the device. Document it; the back-out plan must then use a checkpoint or the vendor package.

## 12. Final Solution

LNX01: no sudo rule for `intern`, cron script `root:root 0755`, no non-package SUID files,
`curl` unheld and updated, Lynis index improved. CL01: service path quoted, `C:\Lab Apps` read-only
for Users, AlwaysInstallElevated 0 in both hives, `helpdesk` removed from Administrators,
driver rollback tested, updates installed, two change records closed with evidence.

## 13. Lessons Learned

- Most escalations come from configuration, not zero-days — enumeration scripts find them in minutes.
- Any program that can run other programs (find, vim, less, msiexec with AIE) is equivalent to a shell when granted elevated rights.
- Fixes must be expressed as baseline settings so configuration management can detect drift.
- Every update — package, driver, firmware — needs a back-out plan *before* it is applied.
- A standards-based audit (Lynis, CIS) turns "more secure" into a number you can report.

## 14. Cleanup and Reset

1. LNX01: `sudo bash scripts/setup-linux-misconfig.sh --undo` (idempotent after remediation); `sudo userdel -r intern` if not needed.
2. CL01: `.\Set-LabWindowsMisconfig.ps1 -Undo` (elevated).
3. Or revert both VMs to `pre-03-05`.
