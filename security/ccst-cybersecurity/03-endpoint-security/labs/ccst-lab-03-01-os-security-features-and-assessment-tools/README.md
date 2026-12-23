# Lab 03-01 — OS Security Features, Permissions and Endpoint Assessment Tools

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-03-01-os-security-features-and-assessment-tools` |
| Track / Module | Security — CCST Cybersecurity — [03 Endpoint Security Concepts](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | Hyper-V, VMware Workstation, VirtualBox (GNS3 with QEMU templates optional) |
| Requirements | Windows 11 Enterprise evaluation (free, 90 days), Ubuntu Server 24.04 LTS (free); optional Mac you own; not CML-Free compatible |
| Exam mapping | CCST Cybersecurity 100-160 — 3.1, 3.2, 3.3 |
| Validation status | Static review — commands and scripts not executed in a live lab |

## 1. Objective

- Read and change the state of Microsoft Defender Antivirus and Windows Defender Firewall from PowerShell.
- Turn on a default-deny host firewall on Ubuntu with `ufw` and allow one service from the lab subnet only.
- Set least-privilege permissions on a Windows folder with `icacls` and on a Linux folder with `chmod`/`chown`.
- Use `netstat`/`ss`, `nslookup` and `tcpdump` to see listening ports, DNS answers and packets, and prove what the firewall allows or drops.
- Produce a first hardware and software inventory, check disk encryption and make a backup whose integrity is proven with SHA-256 hashes.

## 2. Scenario

You have just joined the IT team of *Example Dental Group*, a small practice with a handful of
Windows laptops and one Linux server. Nobody has ever written down how the devices are
protected. Your manager asks for a quick "health card" of one laptop (CL01) and the Linux
server (LNX01): is anti-malware on, is the firewall on and what does it allow, who can read
the HR folder, what is the device and what software runs on it, and do we have a working
backup of the practice data?

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| CL01 | User endpoint | Windows 11 Enterprise evaluation (Pro works; Home has no BitLocker management) | 2 / 4 GB | 1 |
| LNX01 | Linux endpoint, lab DNS server (`dnsmasq`) | Ubuntu Server 24.04 LTS | 1 / 2 GB | 1 |
| LAB-NET | Isolated virtual switch | Hyper-V private switch / VMware LAN segment / VirtualBox internal network | — | 1 |
| Mac (optional) | macOS comparison | A Mac you own, macOS 14 or later | — | 0–1 |

Give LNX01 a temporary second NAT adapter (or NAT on the only adapter) to run
`scripts/setup-lnx01.sh`, then remove it. Take a VM checkpoint/snapshot of both VMs named
`clean` before task 1.

## 4. Topology

```mermaid
flowchart LR
    CL01["CL01 (Windows 11)<br/>Ethernet 10.0.10.21/24"] --- NET(("LAB-NET<br/>10.0.10.0/24<br/>isolated"))
    LNX01["LNX01 (Ubuntu 24.04)<br/>ens3 10.0.10.31/24<br/>dnsmasq: lab.example.com"] --- NET
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| CL01 | Ethernet | 10.0.10.21/24 | none (isolated) | 10.0.10.31 | Windows endpoint |
| LNX01 | ens3 | 10.0.10.31/24 | none (isolated) | 127.0.0.53 (local resolver) | Linux endpoint + lab DNS |

Interface names differ by hypervisor (`ens3`, `ens33`, `enp0s3`, `eth0`); check with `ip -br a`.

## 6. VLAN Table

Not applicable — a single flat isolated segment (untagged virtual switch); VLANs are not part of this lab.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/setup-lnx01.sh](scripts/setup-lnx01.sh) | LNX01 | Installs `tcpdump`, `dnsmasq`, `lshw`; publishes `lab.example.com` records; creates users `alice`, `bob`, `intern` and group `hr` |
| [scripts/inventory-linux.sh](scripts/inventory-linux.sh) | LNX01 | Read-only hardware summary and package inventory (CSV) |
| [scripts/Get-LabEndpointBaseline.ps1](scripts/Get-LabEndpointBaseline.ps1) | CL01 | Read-only Defender, firewall, BitLocker, hardware and software report (CSV) |
| [scripts/Backup-LabData.ps1](scripts/Backup-LabData.ps1) | CL01 | robocopy backup with SHA-256 verification (`-WhatIf` supported) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Address the VMs and test reachability (both)**

1. On LNX01 create `/etc/netplan/50-lab.yaml` (mode 600), run `sudo netplan apply`, then `ip -br a`:
   ```yaml
   network:
     version: 2
     ethernets:
       ens3:
         dhcp4: false
         addresses: [10.0.10.31/24]
   ```
2. On CL01 (elevated PowerShell): `New-NetIPAddress -InterfaceAlias Ethernet -IPAddress 10.0.10.21 -PrefixLength 24` and `Set-DnsClientServerAddress -InterfaceAlias Ethernet -ServerAddresses 10.0.10.31`.
3. From LNX01 run `ping -c 3 10.0.10.21`. Write down the result: with the Windows firewall at its defaults, ICMP echo from another host is normally **blocked**.

**Task 2 — Microsoft Defender Antivirus (CL01, 3.1)**

1. Open *Windows Security → Virus & threat protection* and note the state of real-time protection, cloud-delivered protection and Tamper Protection.
2. Read the same facts from PowerShell:
   ```powershell
   Get-MpComputerStatus | Select-Object AMServiceEnabled, RealTimeProtectionEnabled, IsTamperProtected, AntivirusSignatureVersion, AntivirusSignatureAge
   Get-MpPreference | Select-Object ExclusionPath, ExclusionExtension, ExclusionProcess
   ```
3. Explain in your notes why an exclusion list (even an empty one) is part of the security check: attackers add exclusions to hide.

**Task 3 — Windows Defender Firewall (CL01, 3.1 + 3.2)**

1. `Get-NetFirewallProfile | Select-Object Name, Enabled, DefaultInboundAction, LogBlocked` — record all three profiles; `Get-NetConnectionProfile` shows which profile the lab NIC uses.
2. Turn on logging of dropped packets: `Set-NetFirewallProfile -Profile Domain,Private,Public -LogBlocked True`.
3. On LNX01 start a capture: `sudo tcpdump -i ens3 -nn icmp`. From LNX01 (second SSH/console session) `ping -c 3 10.0.10.21`. You see **only echo requests**, no replies — the packet reaches CL01 and the host firewall drops it.
4. Read the drop on CL01: `Get-Content $env:SystemRoot\System32\LogFiles\Firewall\pfirewall.log -Tail 10` (look for `DROP ICMP 10.0.10.31 10.0.10.21`).
5. Allow echo only from the lab subnet:
   ```powershell
   New-NetFirewallRule -DisplayName "LAB ICMPv4 echo from LAB-NET" -Direction Inbound -Protocol ICMPv4 -IcmpType 8 -RemoteAddress 10.0.10.0/24 -Action Allow
   ```
6. Repeat the ping; tcpdump now shows `ICMP echo request` **and** `ICMP echo reply`.

**Task 4 — ufw on Ubuntu (LNX01, 3.1)**

1. `sudo ufw status verbose` (inactive by default on Ubuntu Server).
2. Add the SSH rule **before** enabling, so you do not lock yourself out:
   ```bash
   sudo ufw default deny incoming
   sudo ufw default allow outgoing
   sudo ufw allow from 10.0.10.0/24 to any port 22 proto tcp
   sudo ufw allow from 10.0.10.0/24 to any port 53
   sudo ufw logging on
   sudo ufw enable
   sudo ufw status numbered
   ```
3. Compare the two firewalls in a short table in your notes (default action, rule syntax, logging location: `pfirewall.log` vs `/var/log/ufw.log`).

**Task 5 — Command line and permissions (both, 3.1)**

1. CL01, Command Prompt then PowerShell — create the HR folder and a local group:
   ```cmd
   mkdir C:\LabData\HR
   net localgroup LAB-HR /add
   icacls C:\LabData\HR
   ```
   Note the inherited entries (`Users:(OI)(CI)(RX)` etc. — every local user can read it).
2. Remove inheritance and grant only what is needed:
   ```cmd
   icacls C:\LabData\HR /inheritance:r /grant:r "Administrators:(OI)(CI)F" "SYSTEM:(OI)(CI)F" "LAB-HR:(OI)(CI)M"
   icacls C:\LabData\HR
   ```
3. Show the same ACL as objects in PowerShell: `(Get-Acl C:\LabData\HR).Access | Format-Table IdentityReference, FileSystemRights, AccessControlType, IsInherited`.
4. LNX01 — the Linux equivalent:
   ```bash
   sudo mkdir -p /srv/hr && sudo chown root:hr /srv/hr && sudo chmod 2770 /srv/hr
   ls -ld /srv/hr
   sudo -u alice touch /srv/hr/salaries.ods && ls -l /srv/hr
   sudo -u bob ls /srv/hr        # expected: Permission denied
   umask
   ```
5. Optional macOS (your own Mac): `ls -le ~/Documents` shows POSIX bits plus ACLs; `fdesetup status`, `/usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate`, `spctl --status` (Gatekeeper) and `csrutil status` (SIP). Record them next to the Windows and Linux results.

**Task 6 — netstat/ss and nslookup (both, 3.2)**

1. CL01: `netstat -ano | findstr LISTENING`. Pick three PIDs and identify them: `Get-Process -Id <PID>` or `tasklist /fi "PID eq <PID>"`. Elevated: `netstat -anob` shows the executable directly.
2. LNX01: `sudo ss -tulpn` (modern) and, after `sudo apt install net-tools` if allowed, `netstat -tulpn`. Confirm that `dnsmasq` listens on `10.0.10.31:53` and `sshd` on `:22`.
3. From CL01 open an SSH session to LNX01 (`ssh alice@10.0.10.31`); while it is open run `netstat -ano | findstr :22` on CL01 and `ss -tn state established` on LNX01. Match the four-tuple on both sides.
4. DNS lookups from CL01:
   ```cmd
   nslookup lnx01.lab.example.com
   nslookup 10.0.10.31
   nslookup -type=MX lab.example.com
   nslookup -type=TXT lab.example.com 10.0.10.31
   nslookup doesnotexist.lab.example.com
   ```
   Record the answering server, the record, and the `NXDOMAIN`/"Non-existent domain" answer for the last query.
5. Capture the DNS conversation on LNX01: `sudo tcpdump -i ens3 -nn -w /tmp/dns-lab.pcap port 53`, repeat two lookups, stop with Ctrl+C, then `tcpdump -nn -r /tmp/dns-lab.pcap`. Identify query ID, record type and answer in each line.

**Task 7 — Inventory, encryption and backup (both, 3.3)**

1. CL01: `.\scripts\Get-LabEndpointBaseline.ps1 -OutputPath C:\LabReports` (copy the scripts folder to the VM first). Open the CSVs: model, serial number, BIOS version, OS build, number of installed programs.
2. Check encryption: `manage-bde -status C:` and `Get-BitLockerVolume`. A VM without a virtual TPM usually shows *Fully Decrypted / Protection Off* — record it as a **finding**, do not enable BitLocker in this lab (lab 03-03 does).
3. LNX01: `sudo bash scripts/inventory-linux.sh /root/inventory` and `lsblk -f` (look for `crypto_LUKS`).
4. Put three sample files in `C:\LabData` (for example `patients.csv`, `HR\salaries.xlsx`, `price-list.txt`), add a second virtual disk (E:) to CL01 or use `C:\Backups` as a stand-in, and run:
   ```powershell
   .\scripts\Backup-LabData.ps1 -Source C:\LabData -Destination E:\Backups -WhatIf
   .\scripts\Backup-LabData.ps1 -Source C:\LabData -Destination E:\Backups
   ```
5. Write the health card: one table per device with Defender/AV, firewall, permissions, open ports, inventory, encryption and backup result, and mark each line *meets policy* / *finding*.

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| Defender on | `Get-MpComputerStatus` | Real-time protection and signatures current (3.1) |
| Firewall rule scoped | `Get-NetFirewallRule -DisplayName "LAB ICMPv4*" \| Get-NetFirewallAddressFilter` | Only `10.0.10.0/24` may ping (3.1) |
| Firewall effect | `tcpdump -nn icmp` before/after the rule | Drop vs allow seen on the wire (3.2) |
| ufw | `sudo ufw status verbose` | Default deny incoming, two scoped allows (3.1) |
| Permissions | `icacls C:\LabData\HR`, `ls -ld /srv/hr`, `sudo -u bob ls /srv/hr` | No `Users`/others access; bob denied (3.1) |
| Ports and PIDs | `netstat -ano`, `ss -tulpn` | Each listening port mapped to a known process (3.2) |
| DNS | `nslookup` outputs + pcap | Correct records, server and NXDOMAIN (3.2) |
| Inventory | CSVs in `C:\LabReports`, `/root/inventory` | Hardware and software lists exist (3.3) |
| Backup | `Backup-LabData.ps1` output | All hashes match (3.3) |

## 10. Expected Output

Representative output; versions, PIDs and times differ.

```text
PS> Get-MpComputerStatus | Select-Object RealTimeProtectionEnabled, IsTamperProtected, AntivirusSignatureAge
RealTimeProtectionEnabled IsTamperProtected AntivirusSignatureAge
------------------------- ----------------- ---------------------
                     True              True                     0

lnx01$ sudo tcpdump -i ens3 -nn icmp        (before the rule)
10:02:11.104512 IP 10.0.10.31 > 10.0.10.21: ICMP echo request, id 3, seq 1, length 64
10:02:12.128440 IP 10.0.10.31 > 10.0.10.21: ICMP echo request, id 3, seq 2, length 64

lnx01$ sudo tcpdump -i ens3 -nn icmp        (after the rule)
10:05:40.511020 IP 10.0.10.31 > 10.0.10.21: ICMP echo request, id 4, seq 1, length 64
10:05:40.511534 IP 10.0.10.21 > 10.0.10.31: ICMP echo reply, id 4, seq 1, length 64

C:\> icacls C:\LabData\HR
C:\LabData\HR BUILTIN\Administrators:(OI)(CI)(F)
              NT AUTHORITY\SYSTEM:(OI)(CI)(F)
              CL01\LAB-HR:(OI)(CI)(M)
Successfully processed 1 files; Failed processing 0 files

lnx01$ sudo -u bob ls /srv/hr
ls: cannot open directory '/srv/hr': Permission denied

C:\> nslookup lnx01.lab.example.com
Server:  UnKnown
Address:  10.0.10.31

Name:    lnx01.lab.example.com
Address:  10.0.10.31

lnx01$ sudo ss -tulpn
Netid State  Recv-Q Send-Q Local Address:Port Peer Address:Port Process
udp   UNCONN 0      0         10.0.10.31:53        0.0.0.0:*     users:(("dnsmasq",pid=812,fd=4))
tcp   LISTEN 0      32        10.0.10.31:53        0.0.0.0:*     users:(("dnsmasq",pid=812,fd=5))
tcp   LISTEN 0      4096               *:22              *:*     users:(("sshd",pid=701,fd=3))

PS> .\Backup-LabData.ps1 -Source C:\LabData -Destination E:\Backups
Backup verified: 3 files, all SHA-256 hashes match. Manifest: E:\Backups\LabData-20261220-1015.sha256.csv
```

`Server: UnKnown` appears because no PTR record exists for the server address in the reverse
zone `nslookup` asks first; with `ptr-record` configured as in the setup script it shows
`lnx01.lab.example.com`.

## 11. Troubleshooting Scenarios

**Fault A — "Ping still fails after the rule"**

- Break: create the rule with `-RemoteAddress 10.0.20.0/24` (wrong subnet).
- Symptom: tcpdump still shows requests without replies; `pfirewall.log` still logs `DROP`.
- Diagnose: `Get-NetFirewallRule -DisplayName "LAB ICMPv4*" | Get-NetFirewallAddressFilter`.
- Root cause: rule scope does not match the source address.
- Fix: `Set-NetFirewallRule -DisplayName "LAB ICMPv4 echo from LAB-NET" -RemoteAddress 10.0.10.0/24`.

**Fault B — "SSH to LNX01 stopped working"**

- Break: `sudo ufw delete allow from 10.0.10.0/24 to any port 22 proto tcp` (from the VM console).
- Symptom: `ssh` from CL01 times out; `netstat -ano` on CL01 shows `SYN_SENT` to `10.0.10.31:22`.
- Diagnose: on LNX01 `sudo tail /var/log/ufw.log` shows `[UFW BLOCK] ... SRC=10.0.10.21 ... DPT=22`; `sudo ufw status numbered`.
- Fix: re-add the scoped allow rule.

**Fault C — "bob can read HR files"**

- Break: `sudo chmod 2775 /srv/hr`.
- Symptom: `sudo -u bob ls /srv/hr` lists files.
- Diagnose: `ls -ld /srv/hr` shows `drwxrwsr-x` (others r-x).
- Fix: `sudo chmod 2770 /srv/hr`; check files too (`find /srv/hr -perm -o=r`).

## 12. Final Solution

CL01: Defender real-time protection and Tamper Protection on, no exclusions; all firewall
profiles enabled with dropped-packet logging and one inbound ICMPv4 echo rule scoped to
`10.0.10.0/24`; `C:\LabData\HR` without inheritance, `Administrators`/`SYSTEM` Full Control,
`LAB-HR` Modify. LNX01: `ufw` default deny incoming with SSH and DNS allowed from the lab
subnet only; `/srv/hr` owned `root:hr`, mode `2770`. Inventory CSVs from
[Get-LabEndpointBaseline.ps1](scripts/Get-LabEndpointBaseline.ps1) and
[inventory-linux.sh](scripts/inventory-linux.sh), BitLocker status recorded as a finding, and
a backup verified by [Backup-LabData.ps1](scripts/Backup-LabData.ps1).

## 13. Lessons Learned

- A packet capture is the referee: it shows whether traffic reached the host and whether it was answered.
- Scope firewall allow rules by source; "allow from Any" is the most common host-firewall weakness.
- Inheritance is why folders are "accidentally" readable by everyone — always look at the effective ACL.
- `netstat`/`ss` + process ID turns "a port is open" into "this program is listening", which is the question that matters.
- An inventory and a *verified* backup are security controls: you cannot protect or restore what you do not know you have.

## 14. Cleanup and Reset

1. CL01: `Remove-NetFirewallRule -DisplayName "LAB ICMPv4 echo from LAB-NET"`; `Set-NetFirewallProfile -All -LogBlocked False`; `Remove-Item C:\LabData, C:\LabReports -Recurse`; `net localgroup LAB-HR /delete`.
2. LNX01: `sudo ufw --force reset && sudo ufw disable`; `sudo rm -rf /srv/hr /root/inventory /tmp/dns-lab.pcap`; keep `dnsmasq` if you continue with lab 03-02, otherwise `sudo apt purge dnsmasq`.
3. Or simply revert both VMs to the `clean` checkpoint/snapshot.
