# Lab 03-04 — Central Logging, Audit Policy and Anomaly Hunting

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-03-04-central-logging-and-anomaly-hunting` |
| Track / Module | Security — CCST Cybersecurity — [03 Endpoint Security Concepts](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | Hyper-V, VMware Workstation, VirtualBox (GNS3 with QEMU templates optional) |
| Requirements | Windows 11 Enterprise evaluation, Sysmon (free), 2 × Ubuntu Server 24.04 LTS, temporary NAT for packages; not CML-Free compatible |
| Exam mapping | CCST Cybersecurity 100-160 — 3.2, 3.5, 3.6 |
| Validation status | Static review — configurations and scripts not executed in a live lab |

> **Safety:** the "beacon" is a benign PowerShell loop that only requests a lab URL and refuses
> any non-lab host. All targets are lab VMs you own.

## 1. Objective

- Turn on the Windows audit policy that security monitoring needs (logon, account management, process creation with command line) and install Sysmon with a small configuration.
- Build a central **syslog** collector with rsyslog over TCP and forward a Linux server's logs to it; add `auditd` watches on identity and sudo files.
- Generate benign suspicious activity and find it again: failed-logon bursts, a new account added to Administrators, a scheduled task, file changes in a share, and a periodic beacon.
- Use `netstat`, `nslookup` and `tcpdump` to tie a log entry to a process, a name and real packets.
- Review ClamAV and Defender scan logs as part of the same investigation.

## 2. Scenario

The practice's managed-service provider wants evidence that it would *notice* an attack. You
are asked to centralise logs, make sure the right events are recorded, and run a short "purple
team" exercise: one teammate generates suspicious activity from a script list, you find each
item using only logs and endpoint tools, and you write what the anomaly looked like.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| CL01 | Endpoint with Sysmon and audit policy | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LNX01 | Syslog collector, lab DNS, simulated C2 listener (HTTP 8080) | Ubuntu Server 24.04 LTS (dnsmasq from lab 03-01) | 1 / 2 GB | 1 |
| LNX02 | File server: rsyslog forwarder, auditd, ClamAV | Ubuntu Server 24.04 LTS | 1 / 2 GB | 1 |
| LAB-NET | Isolated virtual switch | Hyper-V private switch / VirtualBox internal network | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    CL01["CL01 Windows 11<br/>10.0.10.21<br/>Sysmon + audit policy"] --- NET(("LAB-NET<br/>10.0.10.0/24"))
    LNX02["LNX02 file server<br/>10.0.10.32<br/>auditd, ClamAV"] --- NET
    LNX01["LNX01 collector<br/>10.0.10.31<br/>rsyslog TCP 514, DNS, HTTP 8080"] --- NET
    LNX02 -. "syslog TCP 514" .-> LNX01
    CL01 -. "beacon HTTP 8080<br/>updates.badcdn.lab.example.com" .-> LNX01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS | Description |
|---|---|---|---|---|
| CL01 | Ethernet | 10.0.10.21/24 | 10.0.10.31 | Endpoint |
| LNX01 | ens3 | 10.0.10.31/24 | local | Collector / DNS / listener |
| LNX02 | ens3 | 10.0.10.32/24 | 10.0.10.31 | File server |

## 6. VLAN Table

Not applicable — one isolated untagged segment.

## 7. Configuration Files

| File | Install on | Purpose |
|---|---|---|
| [configs/rsyslog-collector.conf](configs/rsyslog-collector.conf) | LNX01 `/etc/rsyslog.d/10-collector.conf` | TCP 514 input, one file per host/program |
| [configs/rsyslog-forward.conf](configs/rsyslog-forward.conf) | LNX02 `/etc/rsyslog.d/90-forward.conf` | Forward all messages over TCP with a disk queue |
| [configs/audit-lab.rules](configs/audit-lab.rules) | LNX02 `/etc/audit/rules.d/lab.rules` | auditd watches and root-command rule |
| [configs/sysmon-lab.xml](configs/sysmon-lab.xml) | CL01 | Minimal Sysmon config (events 1, 3, 11, 13, 22) |
| [scripts/setup-collector.sh](scripts/setup-collector.sh) | LNX01 | Installs collector config, firewall rules, C2 test name |
| [scripts/Start-LabBeaconSimulator.ps1](scripts/Start-LabBeaconSimulator.ps1) | CL01 | Benign periodic HTTP beacon (lab hosts only) |
| [scripts/Get-LabSecurityEvents.ps1](scripts/Get-LabSecurityEvents.ps1) | CL01 | Read-only hunting summary |

## 8. Implementation Steps

**Task 1 — Collector and forwarder (LNX01, LNX02, 3.5)**

1. LNX01: `sudo bash scripts/setup-collector.sh ./configs` (copy the lab folder first). `sudo ss -tlnp | grep 514` must show `rsyslogd`.
2. LNX02: install the forwarder and test it:
   ```bash
   sudo install -m 0644 configs/rsyslog-forward.conf /etc/rsyslog.d/90-forward.conf
   sudo rsyslogd -N1 && sudo systemctl restart rsyslog
   logger -p auth.warning "LAB TEST message from lnx02"
   ```
3. LNX01: `sudo ls -R /var/log/remote/` and `sudo grep "LAB TEST" -r /var/log/remote/`.
4. Prove the transport with tcpdump on LNX01: `sudo tcpdump -i ens3 -nn -A port 514 -c 5` while you run `logger` again on LNX02. Plain TCP syslog is readable on the wire — note that production uses TLS (port 6514).

**Task 2 — auditd on LNX02 (3.5)**

1. `sudo apt install -y auditd && sudo install -m 0640 configs/audit-lab.rules /etc/audit/rules.d/lab.rules && sudo augenrules --load`.
2. `sudo auditctl -l` lists the rules. Create the share: `sudo mkdir -p /srv/share && sudo chmod 1777 /srv/share` (deliberately open, for the exercise).

**Task 3 — Windows audit policy and Sysmon (CL01, 3.5)**

1. Elevated:
   ```cmd
   auditpol /set /subcategory:"Logon" /success:enable /failure:enable
   auditpol /set /subcategory:"User Account Management" /success:enable
   auditpol /set /subcategory:"Security Group Management" /success:enable
   auditpol /set /subcategory:"Process Creation" /success:enable
   auditpol /set /subcategory:"Other Object Access Events" /success:enable
   reg add HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\System\Audit /v ProcessCreationIncludeCmdLine_Enabled /t REG_DWORD /d 1 /f
   ```
   (*Other Object Access Events* produces 4698 scheduled-task events.)
2. Download Sysmon from Microsoft Learn (Sysinternals) with NAT, then `Sysmon64.exe -accepteula -i C:\Lab0304\configs\sysmon-lab.xml`. Check `Get-WinEvent -LogName Microsoft-Windows-Sysmon/Operational -MaxEvents 5`.
3. Increase the Security log size so evidence is not overwritten: `wevtutil sl Security /ms:268435456`.

**Task 4 — Generate the activity (teammate or you, from this list)**

1. CL01: lock the screen and enter a wrong password 5 times; from LNX02 run `smbclient -L //10.0.10.21 -U fakeuser` three times with a wrong password (`sudo apt install -y smbclient`).
2. CL01 (elevated): `net user svc-backup /add` (enter a lab password when prompted with `*`: `net user svc-backup * /add`), then `net localgroup Administrators svc-backup /add`.
3. CL01: `schtasks /create /tn "LabUpdater" /tr "powershell.exe -NoProfile -Command Get-Date" /sc daily /st 23:00`.
4. LNX01 terminal: `cd /srv/c2-sim && python3 -m http.server 8080 --bind 10.0.10.31 2>&1 | tee -a /var/log/c2-sim.log`. CL01: `.\Start-LabBeaconSimulator.ps1 -Minutes 15` in a separate PowerShell window.
5. LNX02: `sudo -u intern cp /etc/hostname /srv/share/notes.txt`; `sudo useradd tempuser`; `sudo bash -c 'echo "tempuser ALL=(ALL) ALL" > /etc/sudoers.d/99-temp'`; then place EICAR in the share and scan: `sudo bash eicar-scan-linux.sh /srv/share` (script from lab 03-02).

**Task 5 — Hunt in the logs (3.5)**

1. CL01: `.\Get-LabSecurityEvents.ps1 -Hours 2`. Identify: the failed-logon burst (account, source, logon type 2 vs 3), `svc-backup` creation (4720) and group add (4732), task `\LabUpdater` (4698), DNS queries to `updates.badcdn.lab.example.com` (Sysmon 22) and periodic connections from `powershell.exe` to `10.0.10.31:8080` (Sysmon 3).
2. Event Viewer: open one Sysmon event 1 for the beacon's `powershell.exe` and read *CommandLine*, *ParentImage* and *Hashes*.
3. LNX01 (central copy of LNX02's logs):
   ```bash
   sudo grep -rh "useradd\|sudo:" /var/log/remote/lnx02/ | tail
   sudo grep -c "GET /ping" /var/log/c2-sim.log
   ```
4. LNX02 audit log:
   ```bash
   sudo ausearch -k identity -i | tail -20
   sudo ausearch -k sudoers -i | grep -E "name=|exe="
   sudo ausearch -k share-write -i | grep -E "auid=|name="
   sudo aureport -au --summary
   ```
   Note how `auid` (the original login user) survives `sudo`.
5. Beaconing anomaly: compute the interval between requests in `/var/log/c2-sim.log` (timestamps 30 s apart = machine-like regularity, a classic sign of C2).

**Task 6 — Tie logs to endpoint tools (3.2)**

1. CL01 while the beacon runs: `netstat -ano | findstr :8080` → PID; `Get-Process -Id <PID> | Select-Object Id, ProcessName, Path, StartTime`; `Get-CimInstance Win32_Process -Filter "ProcessId=<PID>" | Select-Object CommandLine, ParentProcessId`.
2. `nslookup updates.badcdn.lab.example.com` (CL01) — the name resolves to 10.0.10.31; `nslookup 10.0.10.31` shows the reverse name `lnx01.lab.example.com`, a mismatch worth noting in an investigation.
3. LNX01: `sudo tcpdump -i ens3 -nn 'host 10.0.10.21 and tcp port 8080' -w /tmp/beacon.pcap` for two minutes, then `tcpdump -nn -r /tmp/beacon.pcap 'tcp[tcpflags] & tcp-syn != 0'` — one new connection every ~30 s. `tcpdump -nn -A -r /tmp/beacon.pcap | grep "GET /ping"` shows the `id=CL01&n=…` parameter.

**Task 7 — Scan-log review and closing (3.6)**

1. LNX02: read the ClamAV log in `/var/log/clamav/`; confirm the file path is the share, the action (*moved*) and the quarantine location. Find who wrote the file with `sudo ausearch -k share-write -i -f /srv/share`.
2. CL01: `Get-MpThreatDetection` and Defender Operational events — empty if nothing was detected on CL01; run `Start-MpScan -ScanType QuickScan` and confirm a clean result after stopping the beacon (it is a script, not malware, so it is *not* detected — detection depends on logs, not only on anti-malware).
3. Write an anomaly sheet: for each item in task 4 — log source, event ID/line, the normal baseline, why it is anomalous, the endpoint tool that confirmed it.

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| Central logs | `grep "LAB TEST" -r /var/log/remote/` on LNX01 | Syslog forwarding works (3.5) |
| Audit policy | `auditpol /get /category:*` | Required subcategories enabled (3.5) |
| Windows anomalies | `Get-LabSecurityEvents.ps1` | 4625 burst, 4720/4732, 4698, Sysmon 3/22 found (3.5) |
| Linux audit | `ausearch -k identity/sudoers/share-write -i` | Changes attributed to a user (3.5) |
| Process ↔ connection | `netstat -ano` + `Get-Process` | Beacon process identified (3.2) |
| Name ↔ address | `nslookup` forward/reverse | C2 name resolved (3.2) |
| Packets | `/tmp/beacon.pcap` | Regular connections seen on the wire (3.2) |
| Scan logs | ClamAV log + quarantine; Defender quick scan | Detection reviewed and attributed (3.6) |

## 10. Expected Output

Representative output:

```text
== 4625 failed logons by account and source ==
Count Name
----- ----
    5 student, -, 2
    3 fakeuser, 10.0.10.32, 3

== Sysmon network connections (3) from script hosts ==
Count Name
----- ----
   24 C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe, 10.0.10.31, 8080

C:\> netstat -ano | findstr :8080
  TCP    10.0.10.21:50312   10.0.10.31:8080   TIME_WAIT     0
  TCP    10.0.10.21:50318   10.0.10.31:8080   ESTABLISHED   6120

lnx02$ sudo ausearch -k identity -i | tail -3
type=SYSCALL msg=audit(20/12/26 14:02:11.312:812) : arch=x86_64 syscall=openat success=yes ... auid=student uid=root ... comm=useradd exe=/usr/sbin/useradd key=identity

lnx01$ tail -2 /var/log/c2-sim.log
10.0.10.21 - - [20/Dec/2026 14:10:01] "GET /ping?id=CL01&n=19 HTTP/1.1" 404 -
10.0.10.21 - - [20/Dec/2026 14:10:31] "GET /ping?id=CL01&n=20 HTTP/1.1" 404 -
```

## 11. Troubleshooting Scenarios

**Fault A — nothing arrives on the collector**

- Break: `sudo ufw delete allow from 10.0.10.0/24 to any port 514 proto tcp` on LNX01.
- Symptom: `/var/log/remote/lnx02/` stops growing; on LNX02 `sudo ss -tn dst 10.0.10.31:514` shows no established session; queue files appear in `/var/spool/rsyslog/`.
- Fix: restore the rule; queued messages are delivered (that is why the disk queue exists).

**Fault B — no Sysmon events 22**

- Cause: config not applied or schema rejected.
- Diagnose: `Sysmon64.exe -c` prints the active config; System log shows Sysmon errors.
- Fix: `Sysmon64.exe -c sysmon-lab.xml` with the schema version from `Sysmon64.exe -s`.

**Fault C — 4688 events lack the command line**

- Cause: the `ProcessCreationIncludeCmdLine_Enabled` value is missing.
- Fix: add the registry value (task 3) — only new processes get the field.

## 12. Final Solution

LNX02 forwards all syslog over TCP to LNX01 (per-host files in `/var/log/remote/`), auditd
records identity, sudoers and share changes, CL01 records logon, account, group, task and
process events plus Sysmon 1/3/11/13/22, and the anomaly sheet links every generated activity to
its log evidence and to the netstat/nslookup/tcpdump confirmation. Configs in [configs/](configs/).

## 13. Lessons Learned

- Central logging protects evidence and lets you correlate hosts; local logs can be wiped (event 1102).
- Default Windows auditing misses much of what you need; audit policy and Sysmon must be planned.
- Regular, small, periodic connections are suspicious even when the payload looks harmless.
- Anti-malware does not catch everything — the beacon script was invisible to it but obvious in the logs.
- `auid` in auditd and *SubjectUserName* in Windows events attribute actions to a person, even after privilege changes.

## 14. Cleanup and Reset

1. CL01: stop the beacon (Ctrl+C); `schtasks /delete /tn LabUpdater /f`; `net user svc-backup /delete`; `Sysmon64.exe -u` if you do not keep Sysmon for lab 03-06.
2. LNX02: `sudo userdel tempuser; sudo rm /etc/sudoers.d/99-temp; sudo rm -rf /srv/share`; `sudo rm /etc/audit/rules.d/lab.rules && sudo augenrules --load`; remove `90-forward.conf` and restart rsyslog.
3. LNX01: stop the HTTP listener; `sudo rm /etc/dnsmasq.d/c2-sim.conf /tmp/beacon.pcap`; restart dnsmasq. Or revert all VMs to their checkpoints.
