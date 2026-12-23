# Lab 02-03 — Network Agent Connectivity Troubleshooting: Router ACL, Non-TLS Workaround, UDP 15000 and Cloned Images

**Scope:** Modern — KSC 15.1 for Windows, Network Agent 15.x for Windows, Cisco IOSv 15.9. Ports are taken from the KSC 15.1 article *Ports used by Kaspersky Security Center* (checked 2026-12-23): TCP 13000 (TLS) for agents, TCP 14000 optional non-TLS, UDP 15000 on the Network Agent for management signals. `klmover` switches follow the 15.1 klmover article; `-dupfix` follows the article *Incorrect copying of a hard drive image*.

| Item | Value |
|---|---|
| Lab ID | `ksc-lab-02-03-agent-connectivity-troubleshooting` |
| Track / Module | Kaspersky — [02 Discovery and Agent Deployment](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — five interacting faults across router, agent configuration, host firewall, device identity and group placement |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | KSC 15.1 + Network Agent/KES with a learner-obtained Kaspersky trial licence; Windows Server and Windows 11 evaluations (free); Cisco IOSv; a hypervisor that can clone a VM — details in section 3 |
| Exam mapping | Kaspersky official KSC administration training — Network Agent connectivity and troubleshooting (no public exam code) |
| Validation status | Static review — scripts and configs reviewed, not executed on a hypervisor |

## 1. Objective

- Troubleshoot Network Agent connectivity layer by layer: service, DNS, routing/ACL, server port, agent configuration, server-to-agent signals, device identity.
- Read router ACL counters and logs to prove which KSC port is permitted or denied.
- Recognise and undo a non-TLS agent configuration (`klmover -nossl -pn 14000`) and close TCP 14000 on the server.
- Explain the role of UDP 15000 and prove its effect by timing a "synchronize now" request.
- Detect two devices sharing one Network Agent identity after VM cloning and fix it with `klmover -dupfix`.
- Find why a rebuilt device stays in *Unassigned devices*: AD polling result, computer account location and the OU-based moving rule.
- Write a short root-cause note for each fault.

## 2. Scenario

Monday morning ticket: "Since the weekend most HQ workstations show *Not
connected* in KSC, CL01 is fine, CL02 is connected but never starts tasks when
we click *Start*, and the new PC CL03 replaced CL02 in the console."
Weekend changes: the network team applied change 2026-118 ("harden client to
server traffic") on R1; a desktop technician "fixed" CL01 with a command found
on a forum; a hardening GPO test was run on CL02; and CL03 was built by cloning
CL02's virtual disk. You must restore management for every device without
reinstalling anything, and leave the design tighter than before (no non-TLS
agent traffic).

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| R1 | Router, ACL `CLIENTS-TO-SERVERS` on Gi0/1 | Cisco IOSv 15.9 | 1 / 512 MB | 1 |
| DC01 | DC and DNS | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| KSC01 | Administration Server | Windows Server 2022/2025 Desktop Experience | 4 / 8 GB | 1 |
| CL01, CL02 | Managed clients (Network Agent + KES from Lab 02-01) | Windows 11 Enterprise | 2 / 4 GB | 2 |
| CL03 | Clone of CL02 | Windows 11 Enterprise | 2 / 4 GB | 1 |
| LAB-SW, LAB-CL | Segment switches | Hyper-V private virtual switch | — | 2 |

Software and licences: KSC 15.1, Network Agent and KES packages from the
official Kaspersky website (where available in your country) and your own
Kaspersky **trial licence**; Windows Server and Windows 11 evaluations (free).
Cloning a Windows VM without Sysprep is done here **on purpose** to reproduce
the fault; never deploy production images that way.

## 4. Topology

```mermaid
flowchart LR
    subgraph SRV["LAB-SW servers 10.0.100.0/24"]
        DC01["DC01 10.0.100.10"]
        KSC01["KSC01 10.0.100.20<br/>TCP 13000 TLS, TCP 14000 blocked"]
    end
    R1["R1 IOSv<br/>Gi0/0 10.0.100.1<br/>Gi0/1 10.0.10.1<br/>ACL CLIENTS-TO-SERVERS in"]
    subgraph CLI["LAB-CL clients 10.0.10.0/24"]
        CL01["CL01 .51<br/>fault: non-TLS 14000"]
        CL02["CL02 .52<br/>fault: UDP 15000 blocked"]
        CL03["CL03 .53<br/>fault: clone of CL02"]
    end
    SRV ---|"Gi0/0"| R1
    R1 ---|"Gi0/1"| CLI
    CL01 -. "TCP 13000" .-> KSC01
    KSC01 -. "UDP 15000 sync signal" .-> CL02
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.100.1/24 | — | — | Server segment |
| R1 | GigabitEthernet0/1 | 10.0.10.1/24 | — | — | Client segment, ACL in |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | DC, DNS |
| KSC01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Administration Server |
| CL01 | Ethernet | 10.0.10.51/24 | 10.0.10.1 | 10.0.100.10 | Managed client |
| CL02 | Ethernet | 10.0.10.52/24 | 10.0.10.1 | 10.0.100.10 | Managed client |
| CL03 | Ethernet | 10.0.10.53/24 | 10.0.10.1 | 10.0.100.10 | Cloned client (rename to CL03 after cloning) |

## 6. VLAN Table

Not applicable — two untagged virtual switches routed by R1 (VLAN 100 SERVERS and VLAN 10 USERS in a physical design).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg) | R1 | **Broken** start state: ACL permits TCP 14000 to KSC01 instead of 13000 |
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Corrected ACL: TCP 13000 permitted, 14000 falls to the final deny |
| [scripts/Invoke-KscAgentConnectivityFault.ps1](scripts/Invoke-KscAgentConnectivityFault.ps1) | CL01, CL02 | Injects/restores `NonTls14000` (klmover) and `BlockUdp15000` (firewall rule); `-WhatIf` |
| [scripts/Get-KscAgentConnectivityReport.ps1](scripts/Get-KscAgentConnectivityReport.ps1) | Any client | Layered evidence: service, DNS, TCP 13000/14000, UDP 15000 rules, klnagchk; first failing layer as verdict |

## 8. Implementation Steps

### Task 1 — Build the broken state (instructor or before reading section 11)

1. Start from the `ksc-lab-02-01-final` checkpoint: CL01 and CL02 managed, connected.
2. Clone CL02 to CL03 **without** Sysprep and without preparing Network Agent (Hyper-V: export/import with a new ID; VMware/VirtualBox: full clone). Boot CL03 with its network adapter **disconnected** (so CL02's computer account is not touched), leave the domain locally (`Remove-Computer -WorkgroupName LAB -Force`), rename it (`Rename-Computer -NewName CL03 -Restart`), connect the adapter, set 10.0.10.53 and join the domain (`Add-Computer -DomainName corp.example.com -Credential (Get-Credential CORP\Administrator) -Restart`). The new computer account is created in the default `CN=Computers` container.
3. On R1 load [configs/initial/R1.cfg](configs/initial/R1.cfg).
4. On CL01: `.\Invoke-KscAgentConnectivityFault.ps1 -Fault NonTls14000`.
5. On CL02: `.\Invoke-KscAgentConnectivityFault.ps1 -Fault BlockUdp15000`.
6. Wait 20–30 minutes (longer than the default synchronization interval) so the console reflects the faults.

### Task 2 — Triage from the console

On KSC01 (*Managed devices → Workstations/HQ*) record for each device: status,
*Last connected to Administration Server*, *Visible in network*, IP address and
name. Note which devices flip name/IP between refreshes. Build a symptom table
before touching anything.

### Task 3 — Layer by layer on each client

```powershell
.\Get-KscAgentConnectivityReport.ps1 | Format-List -Property * -Exclude RawKlnagchk
```

Run it on CL01, CL02 and CL03. Use the verdict as a starting point, not as the
answer: it stops at the first failing layer.

### Task 4 — Network layer (R1)

```text
R1#show access-lists CLIENTS-TO-SERVERS
R1#show logging | include IPACCESSLOGP
```

Compare the permitted KSC port with the KSC 15.1 port table. Correct the ACL:

```text
R1(config)#ip access-list extended CLIENTS-TO-SERVERS
R1(config-ext-nacl)#no permit tcp 10.0.10.0 0.0.0.255 host 10.0.100.20 eq 14000
R1(config-ext-nacl)#permit tcp 10.0.10.0 0.0.0.255 host 10.0.100.20 eq 13000
R1(config-ext-nacl)#end
```

The new entry is appended after `deny ip any any log` unless you give it a
sequence number lower than the deny; check with `show access-lists` and, if
needed, remove it and re-add it with a sequence number (for example `115 permit ...`).
Compare with [configs/final/R1.cfg](configs/final/R1.cfg).

### Task 5 — Close the legacy port on the server and fix CL01

1. On KSC01 block TCP 14000 explicitly (the port is optional and not used in this design):

```powershell
New-NetFirewallRule -DisplayName 'KSC - Block non-TLS agent port (TCP 14000)' -Direction Inbound `
    -Protocol TCP -LocalPort 14000 -Action Block -Profile Any -Group 'Kaspersky Security Center'
```

2. CL01 now disconnects (it was the only device "working", over non-TLS). Reconfigure it over TLS:

```powershell
.\Invoke-KscAgentConnectivityFault.ps1 -Fault NonTls14000 -Restore
& (Join-Path ${env:ProgramFiles(x86)} 'Kaspersky Lab\NetworkAgent\klnagchk.exe')
```

### Task 6 — Server-to-agent signals (CL02)

1. Measure: in KSC select CL02 → *Force synchronization* (MMC: *Synchronize forcibly*), note the time, and watch *Last connected to Administration Server*. Without UDP 15000 the update waits for the next scheduled synchronization.
2. Remove the block: `.\Invoke-KscAgentConnectivityFault.ps1 -Fault BlockUdp15000 -Restore`, repeat the measurement: the device connects within seconds.
3. Write down why this matters: task starts, policy changes, *Connect to device* and remote diagnostics all rely on the server being able to signal the agent.

### Task 7 — Duplicate identity (CL02 / CL03)

1. In KSC: one device object alternates between CL02 and CL03 names and addresses (or one of them never appears).
2. Delete the shared device object from the KSC group (it represents two machines).
3. On **CL03** (the clone), run once:

```powershell
$na = Join-Path ${env:ProgramFiles(x86)} 'Kaspersky Lab\NetworkAgent'
Stop-Service klnagent
& (Join-Path $na 'klmover.exe') -dupfix
Start-Service klnagent
& (Join-Path $na 'klnagchk.exe')
```

4. Force synchronization on CL02 and CL03: two separate device objects appear (moved by the rules from Lab 02-01/02-02).
5. For future images: stop Network Agent and run `klmover -dupfix` on the reference device **before** capturing it (help topic *Deployment by capturing and copying the image of a device*), and generalise Windows with Sysprep.

### Task 8 — Group placement of the rebuilt device (CL03)

1. After Task 7, CL03 appears as its own device — but in *Unassigned devices*, not in `Workstations/HQ`.
2. Check the discovery side: *Discovery & deployment → Discovery → Active Directory*: last polling time; is CL03 in the polled scope? On DC01:

```powershell
Get-ADComputer CL03 | Select-Object Name, DistinguishedName
```

3. Compare with the moving rule `HQ Workstations from AD` (Lab 02-01): it matches computers in `OU=Workstations,OU=HQ,...` only.
4. Fix: move the account, poll AD again and run the rule:

```powershell
Get-ADComputer CL03 | Move-ADObject -TargetPath 'OU=Workstations,OU=HQ,DC=corp,DC=example,DC=com'
```

Then *Start polling* for the AD scope and, in *Moving rules*, run `HQ Workstations from AD` (*Force* / *Run now*; the rule only moves devices not yet in a group, which applies to CL03). CL03 moves to `Workstations/HQ` and receives the HQ policy.

## 9. Verification

| Command / view (where) | Proves |
|---|---|
| `show access-lists CLIENTS-TO-SERVERS` (R1) | TCP 13000 entry before the deny and counting; no 14000 permit |
| `Get-KscAgentConnectivityReport.ps1` (CL01, CL02, CL03) | Verdict `OK`, `Tcp13000 True`, `Tcp14000 False`, `AgentUseSsl 1`, no UDP 15000 block rule |
| `klnagchk.exe` (each client) | `Use SSL: 1`, SSL port 13000, connection OK |
| *Force synchronization* timing (KSC01) | CL02 reconnects within seconds |
| Device list (KSC01) | CL01, CL02 and CL03 are three distinct devices, all *OK*/connected |
| `Get-ADComputer CL03` (DC01) and `Workstations/HQ` group (KSC01) | CL03 in `OU=Workstations,OU=HQ`, discovered by AD polling and placed by the moving rule |
| `Get-NetTCPConnection -LocalPort 13000 -State Established` (KSC01) | Sessions from 10.0.10.51, .52 and .53 |
| `Get-NetTCPConnection -LocalPort 14000 -State Established` (KSC01) | No sessions |

## 10. Expected Output

Representative output; wording differs between versions and languages.

```text
R1#show access-lists CLIENTS-TO-SERVERS
Extended IP access list CLIENTS-TO-SERVERS
    10 permit udp 10.0.10.0 0.0.0.255 host 10.0.100.10 eq domain (412 matches)
    ...
    110 permit tcp 10.0.10.0 0.0.0.255 host 10.0.100.20 eq 14000 (96 matches)
    120 permit udp 10.0.10.0 0.0.0.255 host 10.0.100.20 eq 13000
    130 permit tcp 10.0.10.0 0.0.0.255 10.0.100.0 0.0.0.255 established (1530 matches)
    140 permit icmp 10.0.10.0 0.0.0.255 10.0.100.0 0.0.0.255 (12 matches)
    150 deny ip any any log (231 matches)
```

```text
PS C:\Lab> .\Get-KscAgentConnectivityReport.ps1 | Format-List -Property * -Exclude RawKlnagchk   # CL01, broken
ComputerName     : CL01
AgentService     : Running
ServerResolvesTo : 10.0.100.20
Tcp13000         : False
Tcp14000         : True
Udp15000Rules    :
AgentServer      : KSC01.corp.example.com
AgentUseSsl      : 0
KlnagchkConnect  : True
Verdict          : 3 Agent configured without TLS (14000) - reconfigure with klmover
```

```text
PS C:\Lab> .\Get-KscAgentConnectivityReport.ps1 | Format-List -Property * -Exclude RawKlnagchk   # CL02, after the ACL fix
ComputerName     : CL02
AgentService     : Running
ServerResolvesTo : 10.0.100.20
Tcp13000         : True
Tcp14000         : False
Udp15000Rules    : LAB FAULT - Block Network Agent UDP 15000 (Block)
AgentServer      : KSC01.corp.example.com
AgentUseSsl      : 1
KlnagchkConnect  : True
Verdict          : 4 Connected, but UDP 15000 blocked: no immediate sync/task start from the server
```

## 11. Troubleshooting Scenarios

### Fault A — Router ACL permits the wrong KSC port

- **Symptoms:** Most clients *Not connected*; ping and AD logon work; `Tcp13000 False` from every client.
- **Diagnose:** `show access-lists CLIENTS-TO-SERVERS` — entry for 14000 has matches, deny counter rising; `show logging` shows denied packets to 10.0.100.20 port 13000.
- **Root cause:** The change request listed 14000 (optional non-TLS) instead of 13000 (TLS).
- **Fix:** Permit TCP 13000 before the deny; remove the 14000 entry ([final R1.cfg](configs/final/R1.cfg)).

### Fault B — Agent moved to non-TLS as a workaround (CL01)

- **Symptoms:** CL01 is the only connected device while the ACL is wrong; after the ACL fix and the 14000 block on KSC01, CL01 disconnects.
- **Diagnose:** klnagchk `Use SSL: 0`; `Get-NetTCPConnection -RemotePort 14000` on CL01.
- **Root cause:** `klmover -nossl -pn 14000` was run on the client.
- **Fix:** `klmover -address KSC01.corp.example.com` (TLS is the default when `-nossl` is absent). Keep 14000 blocked on the server so the workaround cannot return silently.

### Fault C — UDP 15000 blocked on the client (CL02)

- **Symptoms:** Device is connected and receives policies, but tasks started from the console and *Force synchronization* happen only after minutes.
- **Diagnose:** The report lists a block rule for UDP 15000; timing test from Task 6.
- **Root cause:** The server signals the agent on UDP 15000 to connect immediately; without it the agent waits for its next synchronization interval.
- **Fix:** Remove the block rule; if a hardening GPO caused it, add an allow rule for UDP 15000 from the server segment in the GPO.

### Fault D — Cloned image shares one agent identity (CL02/CL03)

- **Symptoms:** One device object alternates between two names/addresses; statuses, events and tasks of the two machines are mixed.
- **Diagnose:** Device properties change at each synchronization; both machines show a successful klnagchk.
- **Root cause:** Network Agent's device identity was copied with the disk; the server cannot tell the two machines apart.
- **Fix:** Delete the device object, run `klmover -dupfix` once on the clone with the agent stopped, start the agent. Prevent with `-dupfix` before image capture.

### Fault E — Rebuilt device stuck in *Unassigned devices*

- **Symptoms:** CL03 is connected and protected but has no HQ policy; it sits in *Unassigned devices*.
- **Diagnose:** `Get-ADComputer CL03` → `CN=CL03,CN=Computers,...`; the moving rule's AD condition names `OU=Workstations,OU=HQ`; AD polling shows CL03 outside that OU.
- **Root cause:** Domain joins without a target OU land in the default container; the OU-based moving rule never matches.
- **Fix:** Move the computer account (or join with `Add-Computer -OUPath`), poll AD, run the moving rule. Prevention: redirect the default computer container (`redircmp`) or add an IP-range catch-all rule (Lab 02-02).

## 12. Final Solution

- R1 `CLIENTS-TO-SERVERS` permits domain services to DC01, TCP 13000 and UDP 13000 to KSC01, established TCP and ICMP; everything else denied and logged ([final R1.cfg](configs/final/R1.cfg)).
- KSC01 blocks TCP 14000 inbound; all agents use TLS on 13000.
- CL01 reconfigured with `klmover -address KSC01.corp.example.com`; CL02 accepts UDP 15000; CL03 has its own agent identity after `klmover -dupfix`.
- CL03's computer account is in `OU=Workstations,OU=HQ`; AD polling and the moving rule placed it in `Workstations/HQ`.
- Each fault is documented with symptom, evidence, root cause and fix.

## 13. Lessons Learned

- Write firewall requests from the official port table and name the direction: agents → server TCP 13000 (TLS), server → agent UDP 15000.
- A workaround that "makes it green" can lower security: non-TLS agents should be impossible, not just discouraged — block 14000 on the server.
- "Connected but slow to react" usually means UDP 15000 is blocked.
- Images need preparation (`klmover -dupfix` and Sysprep); duplicate identities corrupt inventory, events and task results.
- A device that connects is not automatically managed correctly: check its group and effective policy.
- Troubleshoot in layers and stop at the first failing one, but re-test all layers after each fix: faults hide each other.

## 14. Cleanup and Reset

1. Restore the client faults if still present: `.\Invoke-KscAgentConnectivityFault.ps1 -Fault NonTls14000 -Restore` (CL01) and `-Fault BlockUdp15000 -Restore` (CL02).
2. Delete CL03 (VM and its device object in KSC) and its computer account in AD (`Remove-ADComputer CL03`) unless you keep it; revert CL01/CL02 to `ksc-lab-02-01-final` if preferred.
3. On KSC01 keep or remove the TCP 14000 block rule (`Remove-NetFirewallRule -DisplayName 'KSC - Block non-TLS agent port (TCP 14000)'`) — keeping it is recommended.
4. On R1 load [configs/final/R1.cfg](configs/final/R1.cfg) or the base configuration of the next lab; `clear access-list counters` before reusing the router.
