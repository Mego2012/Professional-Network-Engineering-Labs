# Module 03 — Endpoint Security Concepts

**Scope:** Exam — Cisco CCST Cybersecurity 100-160, domain 3.0 Endpoint Security Concepts (objectives 3.1–3.6)

An *endpoint* is any device a person or a program uses to reach data: a laptop, a desktop,
a server, a phone, a tablet, a point-of-sale terminal, even a smart TV in a meeting room.
Attackers love endpoints because that is where users click, where credentials are typed and
where data is stored. This module starts from zero: what the operating system already gives
you to protect a device, which small command-line tools tell you what a device is doing,
how to prove that a fleet of devices follows a security policy, how to keep software and
firmware patched, how to read logs, and what to do when a scanner finds malware.

> **Lab safety and ethics.** Every lab in this module runs on virtual machines you own in an
> isolated lab network. "Malware" in the labs is the industry-standard **EICAR test file** or a
> benign simulator script written for this course — never real malicious code. Privilege
> escalation is practised only on lab VMs that you deliberately misconfigured yourself. Doing
> the same against systems you do not own or are not authorised to test is illegal in most
> countries and breaks every professional code of ethics (see module 01, *code of ethics*).

## Learning Objectives

After this module you can:

- Compare the built-in security features of Windows, macOS and Linux and name the tool that controls each one (3.1).
- Check and configure Microsoft Defender Antivirus and a host-based firewall (Windows Defender Firewall, `ufw`/`nftables`, the macOS Application Firewall) (3.1).
- Use the command line (Command Prompt, PowerShell, a Linux shell) to read and change file and directory permissions with least privilege (3.1).
- Explain privilege escalation, recognise common misconfigurations that allow it, and fix them (3.1).
- Use `netstat`/`ss`, `nslookup` and `tcpdump` to gather security assessment information from an endpoint (3.2).
- Produce hardware and software inventories, deploy approved programs, verify backups and check encryption against a written policy (3.3).
- Explain how PCI DSS, HIPAA and GDPR shape endpoint controls and how BYOD programmes handle device management, data encryption, app distribution and configuration management (3.3).
- Plan and verify Windows Update, application, driver and firmware updates as part of a patching process (3.4).
- Read Event Viewer, Linux system/application logs, audit logs and syslog, and pick out anomalies (3.5).
- Run malware scans, review scan logs and carry out a structured malware remediation (3.6).

## Exam Mapping

| Objective (CCST Cybersecurity 100-160) | Keywords | Covered in |
|---|---|---|
| 3.1 Describe operating system security concepts | Windows, macOS, Linux; security features incl. Windows Defender and host-based firewalls; CLI and PowerShell; file and directory permissions; privilege escalation | Key Concepts §1–§4; Labs 03-01, 03-03, 03-05 |
| 3.2 Demonstrate familiarity with endpoint tools that gather security assessment information | netstat, nslookup, tcpdump | Key Concepts §5; Labs 03-01, 03-04, 03-06 |
| 3.3 Verify that endpoint systems meet security policies and standards | Hardware inventory (asset management), software inventory, program deployment, data backups, regulatory compliance (PCI DSS, HIPAA, GDPR), BYOD (device management, data encryption, app distribution, configuration management) | Key Concepts §6–§7; Labs 03-01, 03-03, 03-05 |
| 3.4 Implement software and hardware updates | Windows Update, application updates, device drivers, firmware, patching | Key Concepts §8; Labs 03-02, 03-03, 03-05 |
| 3.5 Interpret system logs | Event Viewer, audit logs, system and application logs, syslog, identification of anomalies | Key Concepts §9; Labs 03-02, 03-04, 03-06 |
| 3.6 Demonstrate familiarity with malware removal | Scanning systems, reviewing scan logs, malware remediation | Key Concepts §10; Labs 03-02, 03-04, 03-06 |

## Key Concepts

### 1. Three desktop operating systems, one set of security goals

Every modern operating system (OS) tries to do the same five things: **identify users**,
**limit what each user and program may do**, **protect data at rest**, **filter network
traffic** and **record what happened**. Only the tool names change.

| Security goal | Windows 10/11 | macOS | Linux (Ubuntu as example) |
|---|---|---|---|
| Accounts and login | Local accounts, Microsoft/Entra ID accounts, Windows Hello | Local accounts, Touch ID, FileVault unlock | Local users in `/etc/passwd`, hashes in `/etc/shadow`, PAM |
| Admin rights | User Account Control (UAC) prompt, *Administrators* group | Admin users, `sudo` | `sudo` group, `/etc/sudoers` |
| Anti-malware | **Microsoft Defender Antivirus** (built in) | XProtect + Gatekeeper + notarisation | None by default; ClamAV or commercial EDR added |
| Host firewall | **Windows Defender Firewall with Advanced Security** | Application Firewall (+ `pf` packet filter) | `nftables` kernel firewall; `ufw` or `firewalld` front ends |
| Disk encryption | BitLocker / Device Encryption | FileVault | LUKS (`cryptsetup`) |
| App control | Smart App Control, AppLocker, WDAC (App Control for Business) | Gatekeeper, System Integrity Protection (SIP) | AppArmor (Ubuntu), SELinux (RHEL family) |
| Logging | Event Viewer / Windows Event Log | Unified Logging (`log show`) | `systemd-journald` (`journalctl`), `rsyslog` files in `/var/log` |
| Updates | Windows Update, Microsoft Store, `winget` | Software Update, App Store | `apt`, `unattended-upgrades`, `snap`, `fwupd` |

**Hardening** (module 01) means switching these features on, removing what you do not
need, and writing down the expected state so you can check it later.

#### Microsoft Defender Antivirus and Windows Security

*Windows Defender* is the older name; the antivirus is now **Microsoft Defender
Antivirus**, managed from the *Windows Security* app. Important pieces:

- **Real-time protection** scans files when they are opened, written or executed.
- **Cloud-delivered protection** asks Microsoft's cloud about unknown files.
- **Security intelligence** (signature) updates arrive through Windows Update or `Update-MpSignature`.
- **Tamper Protection** stops programs (and attackers) from switching protection off.
- **Quarantine** moves a detected file to a protected store so it cannot run but can be restored if it was a false positive.
- **Microsoft Defender Offline scan** reboots into a trusted environment to catch malware that hides while Windows runs.

```powershell
Get-MpComputerStatus | Select-Object AMServiceEnabled, RealTimeProtectionEnabled, AntivirusSignatureAge, IsTamperProtected
```

#### Host-based firewalls

A **network firewall** protects a whole segment; a **host-based firewall** protects one
device, even when the device is on a hotel Wi-Fi network. Windows uses three **profiles**
(Domain, Private, Public) so a laptop can be strict in public and relaxed at the office.

| Task | Windows (PowerShell) | Linux (`ufw`) | macOS |
|---|---|---|---|
| Show state | `Get-NetFirewallProfile` | `sudo ufw status verbose` | `/usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate` |
| Default deny inbound | `Set-NetFirewallProfile -All -DefaultInboundAction Block` | `sudo ufw default deny incoming` | `socketfilterfw --setglobalstate on` |
| Allow one service | `New-NetFirewallRule -DisplayName "SSH lab" -Direction Inbound -Protocol TCP -LocalPort 22 -RemoteAddress 10.0.10.0/24 -Action Allow` | `sudo ufw allow from 10.0.10.0/24 to any port 22 proto tcp` | per application (allow/block incoming) |
| Log drops | `Set-NetFirewallProfile -All -LogBlocked True` | `sudo ufw logging on` | `socketfilterfw --setloggingmode on` |

### 2. CLI and PowerShell

Security work is faster and repeatable on the command line.

| Shell | Strength | Example |
|---|---|---|
| Command Prompt (`cmd.exe`) | Old tools still used everywhere (`ipconfig`, `netstat`, `icacls`) | `icacls C:\LabData` |
| **PowerShell** | Returns **objects**, not text; can filter, sort and export to CSV/JSON | `Get-LocalGroupMember Administrators \| Export-Csv admins.csv` |
| Bash / zsh | Linux and macOS default shells; tools chained with pipes | `grep "Failed password" /var/log/auth.log \| wc -l` |

PowerShell has an **execution policy** (for example `RemoteSigned`) that controls which
scripts may run. It is a safety feature, not a security boundary: attackers can bypass it,
so do not rely on it alone. Script logging (*Script Block Logging*, event 4104) is the
control defenders actually use to see malicious PowerShell.

### 3. File and directory permissions

Permissions answer *who* may do *what* to an object. Always apply the **principle of least
privilege**: give the smallest access that still lets people work.

**Windows NTFS** uses Access Control Lists (ACLs). Each Access Control Entry (ACE) gives a
user or group rights such as Read (R), Read & Execute (RX), Modify (M) or Full Control (F).
Permissions are normally **inherited** from the parent folder. A *Deny* entry wins over an
*Allow* entry at the same level. Share permissions (SMB) and NTFS permissions combine: the
**most restrictive** wins.

```cmd
icacls C:\LabData\HR /inheritance:r /grant:r "Administrators:(OI)(CI)F" "LAB-HR:(OI)(CI)M"
icacls C:\LabData\HR
```

`(OI)` object inherit (files), `(CI)` container inherit (subfolders).

**Linux and macOS** use owner / group / others with read (4), write (2) and execute (1):

```text
-rw-r-----  1 alice hr   2048 Dec 20 10:00 salaries.ods      -> 640: owner rw, group r, others none
drwxrws---  2 root  hr   4096 Dec 20 10:00 /srv/hr           -> 2770: setgid keeps group "hr" on new files
```

| Special bit | On a file | On a directory | Risk |
|---|---|---|---|
| SUID (4xxx) | Runs as the file **owner** (often root) | — | A SUID-root program that can spawn a shell = instant root |
| SGID (2xxx) | Runs as the file group | New files inherit the directory group | Usually safe on shared folders |
| Sticky (1xxx) | — | Only the owner can delete their files (`/tmp`) | Missing sticky bit on shared dirs |

### 4. Privilege escalation

**Privilege escalation** means gaining more rights than you were given.

- **Vertical**: a normal user becomes administrator/root.
- **Horizontal**: a user gets the rights of *another* user at the same level (reads a colleague's mailbox).

Most real escalations abuse **misconfiguration**, not clever exploits:

| Platform | Misconfiguration | How to find it | Fix |
|---|---|---|---|
| Linux | `sudo` rule that lets a user run a program able to start a shell (`find`, `vim`, `less`) with NOPASSWD | `sudo -l` | Remove the rule or allow only a fixed script owned by root |
| Linux | Root cron job runs a script that ordinary users can write | `ls -l` on scripts in `/etc/crontab`, `/etc/cron.*` | `chown root:root`, `chmod 755` or stricter |
| Linux | Unexpected SUID binaries | `find / -perm -4000 -type f 2>/dev/null` | `chmod u-s`, remove the copy |
| Windows | Service path with spaces and **no quotes** in a folder users can write | `Get-CimInstance Win32_Service` and check `PathName` | Quote the path, fix folder ACL |
| Windows | Normal users in the local *Administrators* group | `Get-LocalGroupMember Administrators` | Remove; use LAPS for the built-in account |
| Windows | `AlwaysInstallElevated` set in both HKLM and HKCU | `reg query` the two keys | Set to 0 / remove |
| Any | Unpatched local privilege-escalation vulnerability (kernel, driver) | Patch level vs vendor advisories | Patch (objective 3.4) |

Defences: least privilege, patching, removing unneeded SUID/sudo rights, UAC at the default
or higher level, monitoring for new admin-group members (event **4732**) and for new services
(event **7045**).

### 5. Endpoint tools that gather security assessment information

| Tool | Platform | What it tells you | Typical security question |
|---|---|---|---|
| `netstat` | Windows, macOS, Linux (legacy; `ss` is the modern Linux replacement) | Open (listening) ports, active connections, owning process (PID) | "Which program is listening on TCP 4444?" "Who is this laptop talking to?" |
| `nslookup` | All | DNS answers: A/AAAA, MX, TXT, PTR (reverse) records, which DNS server answered | "What IP does this suspicious name resolve to?" "Is our DNS server returning what it should?" |
| `tcpdump` | Linux, macOS (Windows: Wireshark/`pktmon`) | The packets themselves, live or saved to a `.pcap` file | "Is the host really sending this traffic?" "Did the firewall drop it?" |

```text
netstat -ano                     Windows: all connections, numeric, with PID
netstat -anob                    Windows (admin): also the executable name
ss -tulpn                        Linux: TCP/UDP listening sockets with process
nslookup www.example.com         forward lookup using the default DNS server
nslookup -type=MX example.com    mail servers
nslookup 10.0.10.31              reverse (PTR) lookup
nslookup lab.example.com 10.0.10.31   ask a specific DNS server
sudo tcpdump -i ens3 -nn icmp                   show ICMP live, no name resolution
sudo tcpdump -i ens3 -nn -w dns.pcap port 53    save DNS traffic to a file
tcpdump -nn -r dns.pcap                         read it back
```

Reading `netstat` states: `LISTENING` = waiting for connections; `ESTABLISHED` = connection
active; `TIME_WAIT` = recently closed; many `SYN_SENT` to random addresses can mean a worm or
scanner on the host.

### 6. Verifying endpoints against policy and standards

A **security policy** says what must be true ("all laptops encrypted", "only approved
software", "backups every night"). **Standards** give measurable settings, for example the CIS
Benchmarks or Microsoft security baselines. Verification turns the policy into checks.

| Area | What to verify | Tools |
|---|---|---|
| **Hardware inventory (asset management)** | Every device is known: owner, model, serial number, location, OS, warranty, firmware level. Unknown devices = unmanaged risk | `Get-CimInstance Win32_ComputerSystem/Win32_BIOS`, `lshw -short`, `dmidecode -t system`, asset database / CMDB |
| **Software inventory** | Installed programs and versions match the *approved software list*; no unlicensed or end-of-life software | `winget list`, registry *Uninstall* keys, `dpkg-query -W`, `snap list` |
| **Program deployment** | Approved software is installed the same way everywhere, silently and centrally | `winget install --id <id> --silent`, `msiexec /i app.msi /qn`, `apt install -y`, Intune/SCCM/Ansible in production |
| **Data backups** | Backups exist, are recent, are protected (offline/immutable copy) and **restore successfully** | Backup logs, test restore, hash compare |
| **Encryption** | Data at rest encrypted where policy says so | `manage-bde -status`, `Get-BitLockerVolume`, `fdesetup status`, `lsblk -f` / `cryptsetup status` |

The **3-2-1 rule** for backups: at least **3** copies, on **2** different media, **1** off-site
(many organisations add "1 offline/immutable, 0 errors after a test restore" = 3-2-1-1-0).

### 7. Regulatory compliance and BYOD

| Regulation | Applies to | Endpoint expectations (examples) |
|---|---|---|
| **PCI DSS** (Payment Card Industry Data Security Standard, v4.0.1) | Anyone who stores, processes or transmits payment card data | Anti-malware on systems at risk, timely security patches, unique IDs and MFA for access to card data, logging and log review, protection of stored card data |
| **HIPAA** (US Health Insurance Portability and Accountability Act) | US healthcare providers, health plans, clearing houses and their business associates handling protected health information (PHI) | Security Rule safeguards: access control, audit controls, integrity, transmission security; encryption is an "addressable" safeguard that is expected in practice for laptops |
| **GDPR** (EU General Data Protection Regulation) | Anyone processing personal data of people in the EU | "Appropriate technical and organisational measures" (Art. 32) such as encryption and pseudonymisation, plus the ability to restore availability after an incident |

Compliance is the *minimum*; a device can be compliant and still insecure. Module 05 covers
the reporting and notification side of these laws.

**BYOD (Bring Your Own Device)** lets staff use personal phones and laptops for work. The
organisation does not own the device, so it controls the *work data* instead:

| BYOD element | Meaning | Typical control |
|---|---|---|
| **Device management** | Enrol the device so policy can be applied and checked | Mobile Device Management (MDM) or lighter Mobile Application Management (MAM); minimum OS version; no jailbreak/root |
| **Data encryption** | Work data stays encrypted even if the phone is lost | Device encryption required; managed apps encrypt their container; remote *selective wipe* of work data |
| **App distribution** | Users install work apps only from a trusted source | Company portal / managed app store, approved app list, block side-loading |
| **Configuration management** | Settings are pushed and drift is detected | Compliance policies (PIN length, screen lock, OS version), conditional access blocks non-compliant devices |

### 8. Software and hardware updates

**Patching** fixes security vulnerabilities and bugs. A safe patch process is a cycle:

```mermaid
flowchart LR
    A["Inventory<br/>what do we run?"] --> B["Monitor<br/>vendor advisories"]
    B --> C["Assess and prioritise<br/>severity, exposure"]
    C --> D["Test<br/>pilot group"]
    D --> E["Deploy<br/>maintenance window"]
    E --> F["Verify<br/>installed? rebooted?"]
    F --> G["Document<br/>change record"]
    G --> A
```

| Update type | Windows | Linux | Notes |
|---|---|---|---|
| **OS updates** | **Windows Update** (cumulative updates on *Patch Tuesday*, the second Tuesday of each month), WSUS/Intune in companies | `apt update && apt upgrade`, `unattended-upgrades` for security updates | Check with `Get-HotFix`, Settings → Windows Update → Update history; `/var/log/apt/history.log` |
| **Application updates** | Microsoft Store, `winget upgrade`, the app's own updater | `apt`, `snap refresh` | Browsers, PDF readers, Java and VPN clients are common attack targets |
| **Device drivers** | Windows Update *optional updates*, vendor tools; `pnputil /enum-drivers`, Device Manager → **Roll Back Driver** | Mostly in the kernel package; DKMS modules | A bad driver can stop a machine booting: always keep a rollback path |
| **Firmware** (BIOS/UEFI, SSD, NIC, BMC) | Vendor tool or Windows Update (*capsule* updates); `Get-CimInstance Win32_BIOS` shows the version | `fwupdmgr get-devices`, `fwupdmgr get-updates` (LVFS) | Power loss during a firmware update can brick a device; use a UPS and follow the vendor procedure |

Emergency (*out-of-band*) patches skip parts of the normal schedule when a vulnerability is
actively exploited, but they are still recorded in change management.

### 9. Interpreting system logs

| Log source | Where | Examples of useful entries |
|---|---|---|
| **Event Viewer** → Windows Logs → **System** | Drivers, services, shutdowns | 7045 new service installed, 6005/6006 event log started/stopped, 41 unexpected reboot |
| Event Viewer → **Application** | Programs | Application crashes (1000), installer events (MsiInstaller 11707) |
| Event Viewer → **Security** (the Windows **audit log**) | Logons, privilege use, account changes (needs audit policy) | **4624** logon OK, **4625** logon failed, 4672 admin logon, 4688 new process, **4720** user created, **4732** added to local group, 4698 scheduled task created, **1102** audit log cleared |
| Applications and Services Logs | Per-feature logs | Defender `Operational` 1116/1117 (malware detected/action taken), 5001 real-time protection disabled; Sysmon 1/3/22 |
| Linux **syslog** | `/var/log/syslog` (Ubuntu), `journalctl` | Service starts/failures, kernel messages, `UFW BLOCK` lines |
| Linux auth log | `/var/log/auth.log` | `Failed password for invalid user`, `sudo: ... COMMAND=` |
| Linux **audit log** (`auditd`) | `/var/log/audit/audit.log`, `ausearch`, `aureport` | Watched files changed (`-w /etc/passwd -p wa`), execve of selected programs |
| macOS | `log show --predicate ... --last 1h` | Authentication, Gatekeeper decisions |

**Syslog** is also a *protocol* (RFC 5424) for sending log messages over the network (UDP or
TCP 514, or TLS on 6514) to a central collector. Each message has a **facility** (auth,
kern, daemon, local0–7…) and a **severity** from 0 Emergency to 7 Debug. Central logs survive
when an attacker wipes the local copy.

**Identifying anomalies** = knowing *normal* first (a baseline) and then spotting what
differs:

- Many failed logons (4625 / `Failed password`) followed by a success → password guessing that worked.
- Logons at unusual times or from unusual hosts.
- New local admin, new service, new scheduled task, cleared logs (1102).
- Protection turned off (Defender 5001, `ufw` disabled).
- Gaps in the log, or times that jump (wrong clock or tampering) — keep all clocks on NTP.

### 10. Malware scanning and removal

| Step | What you do | Windows example | Linux example |
|---|---|---|---|
| 1. Isolate | Stop the device spreading malware; keep power on for evidence | Disconnect network / host-firewall block-all / EDR isolation | `ufw default deny outgoing`, unplug vNIC |
| 2. Update and **scan** | Latest signatures, quick scan then full scan; offline scan if rootkit suspected | `Update-MpSignature; Start-MpScan -ScanType FullScan`, `Start-MpWDOScan` | `freshclam; clamscan -r -i --log=scan.log /home` |
| 3. **Review scan logs** | Which file, which threat name, what action (quarantined/removed/failed), how it got there | `Get-MpThreatDetection`, Event Viewer Defender 1116/1117, `MpCmdRun -Restore -ListAll` | `scan.log`: `... FOUND`, summary lines |
| 4. **Remediate** | Remove files **and** persistence (Run keys, scheduled tasks, services, cron), close the entry point, change exposed passwords | `Remove-MpThreat`, remove task/user/service | `rm` / quarantine, remove cron/systemd units |
| 5. Verify | Rescan clean, monitor; if trust cannot be restored → **reimage** from a known-good image and restore data from backup | | |
| 6. Document and learn | Ticket, root cause, user training | | |

Signs of infection: unknown processes and connections (§5), disabled protection, new
persistence entries, browser redirects, files renamed/encrypted (ransomware).

**False positives** happen: check the file hash, the detection name and the source before
restoring anything from quarantine.

## Configuration Reference

```powershell
# Windows — protection state and quick fixes (elevated PowerShell)
Get-MpComputerStatus | Select-Object RealTimeProtectionEnabled, AntivirusSignatureLastUpdated
Update-MpSignature
Start-MpScan -ScanType QuickScan
Get-NetFirewallProfile | Select-Object Name, Enabled, DefaultInboundAction, LogBlocked
Set-NetFirewallProfile -Profile Domain,Private,Public -Enabled True -LogBlocked True
New-NetFirewallRule -DisplayName "LAB ICMPv4 from lab LAN" -Direction Inbound -Protocol ICMPv4 -IcmpType 8 -RemoteAddress 10.0.10.0/24 -Action Allow
auditpol /set /subcategory:"Logon" /success:enable /failure:enable
auditpol /set /subcategory:"Process Creation" /success:enable
Get-BitLockerVolume | Select-Object MountPoint, ProtectionStatus, EncryptionPercentage
```

```bash
# Ubuntu — firewall, updates, audit and anti-malware
sudo ufw default deny incoming && sudo ufw default allow outgoing
sudo ufw allow from 10.0.10.0/24 to any port 22 proto tcp && sudo ufw enable
sudo apt update && apt list --upgradable
sudo apt install -y unattended-upgrades && sudo dpkg-reconfigure -plow unattended-upgrades
sudo auditctl -w /etc/passwd -p wa -k identity
sudo apt install -y clamav && sudo freshclam
chmod 640 /srv/hr/salaries.ods; sudo chown root:hr /srv/hr; sudo chmod 2770 /srv/hr
```

## Verification Commands

| Command | What to look for |
|---|---|
| `Get-MpComputerStatus` | `RealTimeProtectionEnabled : True`, signature age 0–1 days, `IsTamperProtected : True` |
| `Get-NetFirewallProfile` | All three profiles `Enabled True`, `DefaultInboundAction Block` (or `NotConfigured` = default block) |
| `netstat -ano` / `ss -tulpn` | Only expected listening ports; map unknown PIDs with `Get-Process -Id <pid>` / `ps -p <pid>` |
| `nslookup <name>` | Server that answered, record returned, `Non-authoritative answer` when served from cache |
| `sudo tcpdump -nn -i <if> <filter>` | Packets in both directions; missing replies = something drops them |
| `icacls <path>` / `ls -l` | Only intended groups have write/modify; no `Everyone:(F)` / no world-writable files |
| `sudo -l`; `find / -perm -4000 -type f 2>/dev/null` | No unexpected sudo rules or SUID programs |
| `Get-HotFix`; `apt list --upgradable` | Latest cumulative update present; no pending security updates |
| `Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4625} -MaxEvents 20` | Failed logon bursts and their source |
| `sudo ausearch -k identity -i` | Who changed `/etc/passwd` and when |
| `Get-MpThreatDetection`; `grep FOUND scan.log` | Threat name, file path, action result |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Ping to a Windows host fails but RDP works | Firewall blocks ICMP echo by default | Add an inbound ICMPv4 type 8 rule limited to the lab subnet |
| `ufw enable` cut off your SSH session | No allow rule for SSH before enabling | Use the VM console; `sudo ufw allow ... port 22` then enable |
| `netstat -b` says "requested operation requires elevation" | Needs administrator rights | Run an elevated prompt, or use `Get-NetTCPConnection` + `Get-Process` |
| `nslookup` answers come from the wrong server | DNS client configured with another resolver | `ipconfig /all`, `resolvectl status`; query a server explicitly |
| `tcpdump` shows nothing | Wrong interface or filter | `tcpdump -D` lists interfaces; start without a filter |
| No 4625/4688 events | Audit policy not enabled | `auditpol /get /category:*`; enable the subcategory |
| Defender does not detect the EICAR file | Real-time protection off, folder excluded, or the file is corrupted | `Get-MpPreference` exclusions; recreate the file exactly; check 5001 events |
| `freshclam` fails | No Internet in the isolated lab or mirror rate-limited | Give the VM temporary NAT access, then return to isolation |
| A driver update caused a blue screen | Incompatible driver | Safe Mode → Device Manager → Roll Back Driver; `pnputil /delete-driver oemNN.inf` |

## Knowledge Check

**Q1.** Which Windows tool shows the owning process of every listening port, and what extra flag needs administrator rights?

<details><summary>Answer</summary>

`netstat -ano` shows the PID of each connection; `netstat -anob` also shows the executable name but must run elevated. PowerShell's `Get-NetTCPConnection` returns `OwningProcess` too.

</details>

**Q2.** A Linux folder shows `drwxrwxrwx`. What is the risk and a better setting for a team folder?

<details><summary>Answer</summary>

Anyone on the system can create, change and delete files there. For a team folder use group ownership and `2770` (owner and group full access, setgid so new files keep the team group, others nothing). Add the sticky bit (`3770`) if users must not delete each other's files.

</details>

**Q3.** What is the difference between vertical and horizontal privilege escalation?

<details><summary>Answer</summary>

Vertical: gaining higher privileges (user → administrator/root). Horizontal: gaining the rights of another account at the same level (user A reads user B's data).

</details>

**Q4.** A sudo rule lets the user `intern` run `/usr/bin/find` as root without a password. Why is this dangerous?

<details><summary>Answer</summary>

`find` can execute other commands (`-exec`), including a shell, which then runs as root. Any program that can start a shell or write arbitrary files must not be allowed through sudo.

</details>

**Q5.** Which four BYOD elements does the CCST objective list, and what does each protect?

<details><summary>Answer</summary>

Device management (enrolment and policy on the device), data encryption (work data unreadable if the device is lost), app distribution (only trusted, managed apps), configuration management (settings pushed and drift detected; non-compliant devices blocked).

</details>

**Q6.** Name the Windows Security log event IDs for a failed logon, a new user account and a cleared audit log.

<details><summary>Answer</summary>

4625 failed logon, 4720 user account created, 1102 audit log cleared.

</details>

**Q7.** Why is firmware patching treated more carefully than application patching?

<details><summary>Answer</summary>

Firmware runs below the OS; an interrupted or wrong update can make the device unbootable ("bricked") and it is harder to roll back. Use vendor procedures, stable power and a tested recovery path.

</details>

**Q8.** After a scanner quarantines a malware file, why is the job not finished?

<details><summary>Answer</summary>

Persistence (scheduled tasks, Run keys, services, cron) may reinstall it, the entry point is still open, credentials may be stolen, and other hosts may be infected. Review scan logs, remove persistence, fix the cause, rescan, monitor, and reimage if trust cannot be restored.

</details>

**Q9.** Which regulation applies to a small online shop in Spain that takes card payments from EU customers?

<details><summary>Answer</summary>

GDPR (personal data of people in the EU) and PCI DSS (payment card data, contractual through the card brands and acquirer). HIPAA does not apply — it is a US healthcare law.

</details>

**Q10.** What does `nslookup -type=MX example.com 10.0.10.31` do?

<details><summary>Answer</summary>

Asks the DNS server at 10.0.10.31 (instead of the default resolver) for the mail exchanger records of example.com.

</details>

## Labs

| Lab | Level | Objectives | Description |
|---|---|---|---|
| [ccst-lab-03-01-os-security-features-and-assessment-tools](labs/ccst-lab-03-01-os-security-features-and-assessment-tools/README.md) | Fundamentals | 3.1, 3.2, 3.3 | Defender and host firewalls on Windows and Ubuntu, NTFS/Linux permissions with least privilege, netstat/ss, nslookup and tcpdump to prove what the firewall does, first hardware/software inventory, BitLocker status and a verified backup |
| [ccst-lab-03-02-updates-logs-and-malware-scanning](labs/ccst-lab-03-02-updates-logs-and-malware-scanning/README.md) | Fundamentals | 3.4, 3.5, 3.6 | Windows Update, winget, driver and firmware inventory, apt and unattended-upgrades; Event Viewer, Get-WinEvent, journalctl and auth.log; EICAR scans with Defender and ClamAV and reading the scan logs |
| [ccst-lab-03-03-endpoint-policy-compliance-audit](labs/ccst-lab-03-03-endpoint-policy-compliance-audit/README.md) | Intermediate | 3.1, 3.3, 3.4 | Audit a small clinic fleet against a written endpoint policy (PCI DSS, HIPAA, GDPR mapping): inventory, approved software, silent deployment, patch level, encryption, backup age, BYOD device register; remediate and re-audit |
| [ccst-lab-03-04-central-logging-and-anomaly-hunting](labs/ccst-lab-03-04-central-logging-and-anomaly-hunting/README.md) | Intermediate | 3.2, 3.5, 3.6 | Windows audit policy and Sysmon, rsyslog central collector, auditd rules; hunt failed logons, new accounts, tasks and a simulated beacon with netstat, nslookup and tcpdump; review ClamAV and Defender scan logs |
| [ccst-lab-03-05-privilege-escalation-and-patch-remediation](labs/ccst-lab-03-05-privilege-escalation-and-patch-remediation/README.md) | Advanced | 3.1, 3.3, 3.4 | Find and fix planted privilege-escalation paths on Ubuntu and Windows, demonstrate one on the lab VM, then a held-package and driver update/rollback with change records and a Lynis before/after hardening score |
| [ccst-lab-03-06-compromised-endpoint-triage-and-remediation](labs/ccst-lab-03-06-compromised-endpoint-triage-and-remediation/README.md) | Advanced | 3.2, 3.5, 3.6 | A benign infection simulator plants persistence, a beacon and EICAR files; triage with netstat, nslookup, tcpdump and logs, remediate with Defender and manual clean-up, prove the host is clean |

### References

- Cisco, *CCST Cybersecurity 100-160 Objective Domains* (see `certifications/ccst-cybersecurity-100-160.yaml`)
- Microsoft Defender Antivirus PowerShell cmdlets: <https://learn.microsoft.com/powershell/module/defender/>
- Windows Defender Firewall with Advanced Security: <https://learn.microsoft.com/windows/security/operating-system-security/network-security/windows-firewall/>
- Windows security audit events: <https://learn.microsoft.com/windows/security/threat-protection/auditing/security-auditing-overview>
- Ubuntu Server documentation — firewall, automatic updates, auditd: <https://documentation.ubuntu.com/server/>
- ClamAV documentation: <https://docs.clamav.net/>
- EICAR anti-malware test file: <https://www.eicar.org/download-anti-malware-testfile/>
- PCI Security Standards Council document library: <https://www.pcisecuritystandards.org/document_library/>
- HHS HIPAA Security Rule: <https://www.hhs.gov/hipaa/for-professionals/security/>
- GDPR text (EUR-Lex, Regulation (EU) 2016/679): <https://eur-lex.europa.eu/eli/reg/2016/679/oj>

## ملخص بالعربية

الـ **Endpoint** هو أي جهاز يستخدمه المستخدم للوصول إلى البيانات: حاسوب محمول أو مكتبي أو خادم أو هاتف. توفر
أنظمة التشغيل الثلاثة **Windows** و **macOS** و **Linux** أدوات حماية مدمجة: مضاد البرمجيات الخبيثة
**Microsoft Defender Antivirus**، والجدار الناري على مستوى الجهاز **Host-based Firewall** مثل Windows Defender Firewall
و `ufw`، وتشفير القرص مثل BitLocker و FileVault و LUKS. نستخدم سطر الأوامر و **PowerShell** لقراءة الصلاحيات
وتعديلها بمبدأ **Least Privilege** (`icacls` في Windows و `chmod`/`chown` في Linux). **Privilege Escalation** هو
حصول المستخدم على صلاحيات أعلى مما مُنح، وغالباً بسبب أخطاء إعداد مثل قاعدة `sudo` خطرة أو مسار خدمة غير مقتبس.

أدوات جمع المعلومات الأمنية: `netstat` لمعرفة المنافذ المفتوحة والاتصالات والعملية المالكة، و `nslookup` لاستعلامات
DNS، و `tcpdump` لالتقاط الحزم. للتحقق من مطابقة الأجهزة للسياسات نجمع **جرد العتاد والبرمجيات**، ونوزع البرامج
المعتمدة بطريقة موحدة، ونتحقق من **النسخ الاحتياطي** باستعادة تجريبية، ونربط الضوابط بمتطلبات **PCI DSS** و
**HIPAA** و **GDPR**. في سياسة **BYOD** نتحكم في بيانات العمل عبر إدارة الجهاز والتشفير وتوزيع التطبيقات وإدارة الإعدادات.

التحديثات تشمل **Windows Update** وتحديثات التطبيقات والـ **Drivers** والـ **Firmware** ضمن دورة **Patching** موثقة مع
خطة تراجع. نقرأ السجلات في **Event Viewer** (مثل 4625 فشل الدخول و 4720 إنشاء مستخدم و 1102 مسح السجل) وسجلات
Linux و **syslog** المركزي و `auditd` لاكتشاف الحالات الشاذة. عند الاشتباه ببرمجية خبيثة: نعزل الجهاز، نفحصه،
نراجع سجلات الفحص، نزيل الملفات وآليات الاستمرار، ثم نعيد الفحص أو نعيد تثبيت النظام. في المختبرات نستخدم ملف
**EICAR** الاختباري فقط، ولا نستخدم برمجيات خبيثة حقيقية أبداً.
