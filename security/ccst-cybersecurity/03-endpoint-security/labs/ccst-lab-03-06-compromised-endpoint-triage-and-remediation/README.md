# Lab 03-06 — Compromised Endpoint Triage and Malware Remediation

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-03-06-compromised-endpoint-triage-and-remediation` |
| Track / Module | Security — CCST Cybersecurity — [03 Endpoint Security Concepts](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | Hyper-V, VMware Workstation, VirtualBox (GNS3 with QEMU templates optional) |
| Requirements | Windows 11 Enterprise evaluation with Sysmon, Ubuntu Server 24.04 LTS (dnsmasq, tcpdump), EICAR + benign simulator only; not CML-Free compatible |
| Exam mapping | CCST Cybersecurity 100-160 — 3.2, 3.5, 3.6 |
| Validation status | Static review — scripts and commands not executed in a live lab |

> **Safety:** `Start-LabInfectionSimulator.ps1` creates *malware-like artefacts* (persistence,
> beacon to a lab-only name, EICAR files). It contains no malicious capability. Run it only on
> the lab VM, after taking a checkpoint. Work in pairs if possible: one person runs the
> simulator without telling the analyst what it does.

## 1. Objective

- Triage a suspected infected endpoint in order of volatility without destroying evidence.
- Use `netstat`, `Get-NetTCPConnection`, `nslookup`, the DNS cache and `tcpdump` to identify the suspicious process, its destination and its timing.
- Use Event Viewer, the Security log and Sysmon to find how persistence was created and when.
- Scan with Microsoft Defender (quick, full, offline option), read the scan logs and quarantine, and decide what the scan did *not* fix.
- Remediate all artefacts, verify with a rescan and a second triage, and make a documented clean-up vs. reimage decision.

## 2. Scenario

The practice manager's laptop (CL01) shows a Windows Security notification "Threats found" and
"runs slowly". The help desk already clicked *Remove*, yet the notification came back the next
morning. You must find out what is really on the machine, remove it completely, and tell the
manager whether the laptop can be trusted again.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| CL01 | Suspected infected endpoint (Sysmon from lab 03-04) | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LNX01 | Lab DNS, simulated C2 listener, packet capture | Ubuntu Server 24.04 LTS | 1 / 2 GB | 1 |
| LAB-NET | Isolated virtual switch | Hyper-V private switch / VirtualBox internal network | — | 1 |

Add a second virtual disk (E:) to CL01 for triage output. Checkpoint `pre-03-06`.

## 4. Topology

```mermaid
flowchart LR
    CL01["CL01 suspect laptop<br/>10.0.10.21/24"] --- NET(("LAB-NET<br/>10.0.10.0/24"))
    LNX01["LNX01<br/>10.0.10.31/24<br/>DNS cdn-sync.lab.example.com<br/>HTTP 8080 listener, tcpdump"] --- NET
    CL01 -. "beacon every 45 s" .-> LNX01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS | Description |
|---|---|---|---|---|
| CL01 | Ethernet | 10.0.10.21/24 | 10.0.10.31 | Suspect endpoint |
| LNX01 | ens3 | 10.0.10.31/24 | local | DNS / listener / sensor |

## 6. VLAN Table

Not applicable — one isolated untagged segment. In production the containment step would move the host to a quarantine VLAN.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/start-c2-listener.sh](scripts/start-c2-listener.sh) | LNX01 | Lab DNS names, HTTP listener log, tcpdump capture |
| [scripts/Start-LabInfectionSimulator.ps1](scripts/Start-LabInfectionSimulator.ps1) | CL01 (as the user, elevated for the account step) | Creates the benign artefacts; `-Cleanup` for reset only |
| [scripts/Invoke-LabTriage.ps1](scripts/Invoke-LabTriage.ps1) | CL01 | Read-only live triage with SHA-256 manifest |

## 8. Implementation Steps

**Task 1 — Set the scene (instructor/partner)**

1. LNX01: `sudo bash scripts/start-c2-listener.sh` (leave running).
2. CL01, elevated PowerShell as the logged-on user: `.\Start-LabInfectionSimulator.ps1`. Defender alerts on the EICAR files. Wait 5 minutes, then hand over.

**Task 2 — First response and volatile data (3.2)**

1. Do **not** reboot or log off (volatile evidence and running processes would be lost). Record the time (UTC) and who is present.
2. Containment decision: in this isolated lab keep the network up to observe; write what you would do in production (EDR isolation, quarantine VLAN, or `New-NetFirewallRule -DisplayName "IR block all out" -Direction Outbound -Action Block` with an allow for the IR collection share).
3. Run `.\Invoke-LabTriage.ps1 -OutputPath E:\Triage` and keep the manifest.
4. Manually: `netstat -ano | findstr 10.0.10.31` → note PID; `Get-CimInstance Win32_Process -Filter "ProcessId=<PID>" | Select-Object Name, CommandLine, ParentProcessId`. The command line reveals `%APPDATA%\SyncHelper\sync.ps1`.
5. `Get-DnsClientCache | Where-Object Entry -like '*lab.example.com'` and `nslookup cdn-sync.lab.example.com` → 10.0.10.31. `nslookup -type=PTR 10.0.10.31` → `lnx01.lab.example.com`: the name the malware uses is not the host's real name.
6. LNX01: stop the capture after ten minutes (`sudo pkill tcpdump`) and analyse:
   ```bash
   tcpdump -nn -r /var/tmp/lab0306/cl01.pcap 'udp port 53' | grep cdn-sync | head
   tcpdump -nn -r /var/tmp/lab0306/cl01.pcap 'tcp port 8080 and tcp[tcpflags] & tcp-syn != 0 and src 10.0.10.21' | awk '{print $1}'
   tcpdump -nn -A -r /var/tmp/lab0306/cl01.pcap 'tcp port 8080' | grep -m3 "GET /update"
   ```
   Calculate the beacon interval from the SYN timestamps (≈45 s).

**Task 3 — Logs: how and when (3.5)**

1. Security log: `Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4720,4732,4698} | Format-List TimeCreated, Id, Message` → account `support.svc` created and added to Administrators; task `\Microsoft\LabSyncHelper` created; *SubjectUserName* shows who did it.
2. Sysmon: event 1 for the hidden `powershell.exe` (CommandLine, ParentImage), event 13 for the `HKCU\...\Run\SyncHelper` value, event 11 for files in `\SyncHelper\`, event 22 for `cdn-sync.lab.example.com`, event 3 for the connections.
3. Defender Operational: 1116 (detected) and 1117 (action) for `update.dat` and `cache.bin` — note that only the EICAR files were detected; the beacon, task, Run key and account were **not**.
4. Build a mini-timeline (UTC) with at least eight entries from these sources.

**Task 4 — Scan and read the scan logs (3.6)**

1. `Update-MpSignature` (if NAT available), then `Start-MpScan -ScanType FullScan` (or `QuickScan` to save time).
2. Review: `Get-MpThreatDetection | Format-List InitialDetectionTime, ThreatID, ActionSuccess, Resources`; *Protection history*; `& "$env:ProgramFiles\Windows Defender\MpCmdRun.exe" -Restore -ListAll` (quarantine contents).
3. Detailed scan log: `& "$env:ProgramFiles\Windows Defender\MpCmdRun.exe" -GetFiles` creates a support cab (`C:\ProgramData\Microsoft\Windows Defender\Support\MpSupportFiles.cab`); open `MPLog-*.log` from the cab and find the detection lines.
4. Explain when you would run **Microsoft Defender Offline** (`Start-MpWDOScan`, reboots the VM — do it only after task 5 if you want to try it): suspected rootkit or protection that cannot be updated.

**Task 5 — Remediate (3.6)**

Do the steps in this order and record each one:
1. Kill the beacon: `Stop-Process -Id <PID> -Force`.
2. Remove persistence: `Unregister-ScheduledTask -TaskPath '\Microsoft\' -TaskName LabSyncHelper -Confirm:$false`; `Remove-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name SyncHelper`.
3. Remove the account: `Remove-LocalGroupMember Administrators support.svc; Remove-LocalUser support.svc`.
4. Remove files: hash first (`Get-FileHash $env:APPDATA\SyncHelper\*`) for the record, then delete the folder. `Remove-MpThreat` clears the active detection records.
5. Credentials: the attacker had admin rights → reset the user's password and any credentials used on the laptop (write it as an action; no real change needed in the lab).
6. Root cause (simulated): unknown — that is why the next task asks for a reimage decision.

**Task 6 — Verify and decide**

1. `.\Invoke-LabTriage.ps1 -OutputPath E:\Triage-after`; compare with the first collection (no connection to 10.0.10.31, no task, no Run key, no extra admin).
2. `Start-MpScan -ScanType QuickScan` → no threats; LNX01 HTTP log shows no new `/update` requests after the kill time.
3. Reboot and re-check (persistence that survived would start the beacon again).
4. Clean-up vs. reimage: write a recommendation using these criteria — was the root cause found, did the attacker have admin rights, can all changes be enumerated, is the device business-critical, is a known-good image and data backup available. With admin-level compromise and unknown entry point, the professional answer is usually **reimage and restore data**.

## 9. Verification

| Check | Evidence | Proves |
|---|---|---|
| Process ↔ connection ↔ name | netstat PID, process command line, nslookup, pcap | Endpoint tools used together (3.2) |
| Beacon timing | SYN timestamps ≈ 45 s apart | Anomaly confirmed on the wire (3.2) |
| Persistence found in logs | 4698, 4720, 4732, Sysmon 1/11/13/22 entries in your timeline | Log interpretation (3.5) |
| Scan logs reviewed | `Get-MpThreatDetection`, MPLog lines, quarantine list | 3.6 |
| Clean | Second triage with no artefacts, clean scan, no new HTTP requests after reboot | Remediation verified (3.6) |
| Decision | Written clean-up vs reimage recommendation | 3.6 |

## 10. Expected Output

Representative output:

```text
C:\> netstat -ano | findstr 10.0.10.31
  TCP    10.0.10.21:51744   10.0.10.31:8080   ESTABLISHED   7340

PS> Get-CimInstance Win32_Process -Filter "ProcessId=7340" | Select-Object Name, CommandLine
Name           CommandLine
----           -----------
powershell.exe "powershell.exe" -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "C:\Users\student\AppData\Roaming\SyncHelper\sync.ps1"

lnx01$ tcpdump -nn -r cl01.pcap 'tcp port 8080 and tcp[tcpflags] & tcp-syn != 0 and src 10.0.10.21' | awk '{print $1}'
15:02:10.114201
15:02:55.180933
15:03:40.247112

lnx01$ tail -1 /var/tmp/lab0306/c2-http.log
10.0.10.21 - - [20/Dec/2026 15:03:40] "GET /update?h=CL01 HTTP/1.1" 404 -
```

## 11. Troubleshooting Scenarios

**Fault A — the beacon is back after reboot** — one persistence entry was missed (usually the Run key, which is per user). Check `06-run-keys.txt` and Sysmon 13; remove it and reboot again.

**Fault B — `nslookup cdn-sync.lab.example.com` fails on CL01** — CL01 uses another DNS server or the dnsmasq file was not loaded. `Get-DnsClientServerAddress`; on LNX01 `sudo systemctl status dnsmasq` and `dig @10.0.10.31 cdn-sync.lab.example.com`.

**Fault C — the pcap is empty** — wrong interface name in `start-c2-listener.sh` (`ip -br a`), or tcpdump was killed with the listener. Restart the capture with the correct interface.

**Fault D — Defender keeps re-alerting on the same file** — the file is recreated by persistence or the threat record was not cleared. Remove persistence first, then `Remove-MpThreat`.

## 12. Final Solution

All six artefacts (beacon process, `sync.ps1`, two EICAR files, scheduled task, Run key,
`support.svc` admin account) are identified with tool evidence and log entries, removed in a
recorded order, and the host passes a second triage, a clean scan and a reboot test. The report
contains the timeline, the scan-log review and a reimage recommendation.

## 13. Lessons Learned

- Anti-malware removed only the files it recognised; persistence and accounts needed a human.
- Triage first, clean later: killing processes or rebooting early destroys evidence.
- Regular outbound connections to a name that does not match the server's real identity are a strong signal.
- Sysmon and the Security log answer *how* and *when*; the scan log answers *what was detected*.
- After admin-level compromise with unknown root cause, reimaging is the safe default.

## 14. Cleanup and Reset

1. CL01: `.\Start-LabInfectionSimulator.ps1 -Cleanup`; delete `E:\Triage*`; remove the IR firewall rule if you created it.
2. LNX01: stop the listener and `sudo pkill tcpdump`; `sudo rm -rf /var/tmp/lab0306 /etc/dnsmasq.d/c2-sim.conf && sudo systemctl restart dnsmasq`.
3. Or revert both VMs to `pre-03-06`.
