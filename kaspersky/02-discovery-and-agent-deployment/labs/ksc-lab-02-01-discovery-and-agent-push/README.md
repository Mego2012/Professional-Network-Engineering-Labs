# Lab 02-01 — Discover Devices and Deploy Network Agent and KES with Push and GPO

**Scope:** Modern — KSC 15.1 for Windows, Network Agent 15.1, KES for Windows 12.x, Windows 11 clients.

| Item | Value |
|---|---|
| Lab ID | `ksc-lab-02-01-discovery-and-agent-push` |
| Track / Module | Kaspersky — [02 Discovery and Agent Deployment](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — core implementation for this module |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | KSC 15.1 + KES for Windows with a learner-obtained Kaspersky trial licence; Windows Server and Windows 11 evaluations (free); Cisco IOSv — details in lab.yaml `requirements` |
| Exam mapping | Kaspersky official KSC administration training — discovery and deployment (no public exam code) |
| Validation status | Static review — scripts reviewed, not executed on a hypervisor |

## 1. Objective

- Enable Active Directory polling and find CL01 and CL02 in *Unassigned devices*.
- Build the group tree `Managed devices/Workstations/HQ` and a moving rule based on the AD OU.
- Prepare clients for push installation (firewall scope, local admin group) and prove readiness with PowerShell.
- Push Network Agent and KES to CL01 with a remote installation task.
- Deploy CL02 with a stand-alone package started by a GPO startup script.
- Verify agent connectivity with `klnagchk` and fix two deployment faults.

## 2. Scenario

After Lab 01-01 the Administration Server is running but manages nothing. The
desktop team wants every HQ workstation managed within a week without visiting
desks. Security insists that client firewalls accept SMB/RPC only from the
Administration Server, that no Domain Admin credential is stored in KSC, and
that a GPO-based fallback exists for laptops that are rarely online when the
push task runs.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| R1 | Router between segments | Cisco IOSv 15.9 | 1 / 512 MB | 1 |
| DC01 | DC, DNS, GPOs, deployment share | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| KSC01 | Administration Server (built in Lab 01-01) | Windows Server 2022/2025 Desktop Experience | 4 / 8 GB | 1 |
| CL01 | Push-installation target | Windows 11 Enterprise | 2 / 4 GB | 1 |
| CL02 | GPO deployment target | Windows 11 Enterprise | 2 / 4 GB | 1 |
| LAB-SW, LAB-CL | Segment switches | Hyper-V private virtual switch | — | 2 |

## 4. Topology

```mermaid
flowchart LR
    subgraph SRV["LAB-SW 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>GPO + share KSCDeploy$"]
        KSC01["KSC01 10.0.100.20<br/>Administration Server"]
    end
    R1["R1<br/>Gi0/0 10.0.100.1 | Gi0/1 10.0.10.1"]
    subgraph CLI["LAB-CL 10.0.10.0/24"]
        CL01["CL01 10.0.10.51<br/>push task"]
        CL02["CL02 10.0.10.52<br/>GPO startup script"]
    end
    SRV --- R1 --- CLI
    KSC01 -. "SMB 445, RPC 135 + dynamic" .-> CL01
    CL02 -. "SMB read \\DC01\KSCDeploy$" .-> DC01
    CL01 -. "TCP 13000" .-> KSC01
    CL02 -. "TCP 13000" .-> KSC01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.100.1/24 | — | — | Server segment |
| R1 | GigabitEthernet0/1 | 10.0.10.1/24 | — | — | Client segment |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | DC, DNS, file share |
| KSC01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Administration Server |
| CL01 | Ethernet | 10.0.10.51/24 | 10.0.10.1 | 10.0.100.10 | Push target |
| CL02 | Ethernet | 10.0.10.52/24 | 10.0.10.1 | 10.0.100.10 | GPO target |

## 6. VLAN Table

Not applicable — two untagged segments on separate virtual switches routed by R1 (would be VLAN 100 SERVERS and VLAN 10 USERS in a physical design).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing between segments |
| [scripts/Enable-KscRemoteInstallPrerequisite.ps1](scripts/Enable-KscRemoteInstallPrerequisite.ps1) | CL01 | Firewall rules scoped to KSC01, local admin group check |
| [scripts/Test-KscRemoteInstallReadiness.ps1](scripts/Test-KscRemoteInstallReadiness.ps1) | KSC01 | DNS, TCP 445/135, ADMIN$ and SCM access test with the install account |
| [scripts/New-KscGpoDeploymentShare.ps1](scripts/New-KscGpoDeploymentShare.ps1) | DC01 | Deployment share, startup wrapper, GPO and link |
| [scripts/Invoke-KlnagchkReport.ps1](scripts/Invoke-KlnagchkReport.ps1) | CL01, CL02 | Run and parse `klnagchk` |

## 8. Implementation Steps

### Task 1 — OUs, groups and computer placement (DC01)

```powershell
$base = 'DC=corp,DC=example,DC=com'
New-ADOrganizationalUnit -Name HQ -Path $base
New-ADOrganizationalUnit -Name Workstations -Path "OU=HQ,$base"
New-ADOrganizationalUnit -Name Pilot -Path "OU=Workstations,OU=HQ,$base"
New-ADGroup -Name GG-KSC-Installers -GroupScope Global -Path "OU=Service Accounts,$base"
Add-ADGroupMember GG-KSC-Installers -Members svc-ksc-install
Get-ADComputer CL01 | Move-ADObject -TargetPath "OU=Workstations,OU=HQ,$base"
Get-ADComputer CL02 | Move-ADObject -TargetPath "OU=Pilot,OU=Workstations,OU=HQ,$base"
```

### Task 2 — Discovery and groups (KSC01 console)

1. *Device discovery → Domain controllers*: enable polling of `corp.example.com`, then **Start poll**.
2. Confirm CL01 and CL02 appear under *Unassigned devices* (Web Console: *Discovery & deployment → Unassigned devices*).
3. Create groups `Workstations` and `Workstations/HQ` under *Managed devices*.
4. Create the moving rule `HQ Workstations from AD` (target `Workstations/HQ`, AD OU `OU=Workstations,OU=HQ,...` including child OUs, apply once per device and after agent reinstall). Run it; both clients move.

### Task 3 — Client prerequisites

Production method: a GPO *SEC - KSC Remote Install Prerequisites* linked to the
Workstations OU enabling *File and Printer Sharing (SMB-In)* and *Remote Service
Management* scoped to 10.0.100.20, plus *Restricted Groups* adding
`CORP\GG-KSC-Installers` to local Administrators. For this lab, run on CL01:

```powershell
.\Enable-KscRemoteInstallPrerequisite.ps1 -AdministrationServer 10.0.100.20 -AddInstallerGroup -IncludeAgentUdp -WhatIf
.\Enable-KscRemoteInstallPrerequisite.ps1 -AdministrationServer 10.0.100.20 -AddInstallerGroup -IncludeAgentUdp
```

Then on KSC01:

```powershell
.\Test-KscRemoteInstallReadiness.ps1 -ComputerName CL01.corp.example.com
```

### Task 4 — Check the installation packages

*Remote installation → Installation packages*: open **Kaspersky Security Center
Network Agent** → *Settings → Connection*: Administration Server
`KSC01.corp.example.com`, port 13000 (SSL), *Use SSL* on. Open the KES package
and choose the components to install (keep defaults for the lab).

### Task 5 — Push to CL01

Create the task *Install application remotely* for group `Workstations/HQ`
(or the selected device CL01): packages Network Agent + KES, *Using operating
system resources through Administration Server*, account `CORP\svc-ksc-install`
(entered in the wizard, stored encrypted by KSC), no automatic reboot. Run it
and watch **Results**. After completion run on CL01:

```powershell
.\Invoke-KlnagchkReport.ps1 -ExpectedServer KSC01.corp.example.com | Format-List -Property * -Exclude RawOutput
```

### Task 6 — GPO deployment to CL02

1. *Installation packages → Create stand-alone installation package*: Network Agent + KES, move device to `Workstations/HQ`. Copy the resulting `.exe` to DC01 (`C:\Temp`).
2. On DC01:

```powershell
.\New-KscGpoDeploymentShare.ps1 -PackagePath C:\Temp\<package>.exe -WhatIf
.\New-KscGpoDeploymentShare.ps1 -PackagePath C:\Temp\<package>.exe
```

3. Add the wrapper as a startup PowerShell script in GPMC (path printed by the script), enable the link, and on CL02 run `gpupdate /force` and restart.
4. After restart: `Get-Content C:\Windows\Temp\KscStartupInstall.log`, then `.\Invoke-KlnagchkReport.ps1`.

## 9. Verification

| Check | Expected |
|---|---|
| Console → *Managed devices/Workstations/HQ* | CL01 and CL02 listed, Network Agent and KES installed, recent *Connected* time |
| `.\Test-KscRemoteInstallReadiness.ps1 -ComputerName CL01.corp.example.com` | Tcp445, Tcp135, AdminShare, ServiceControl = True; NetworkAgent = Running after Task 5 |
| `.\Invoke-KlnagchkReport.ps1` on both clients | ServerAddress KSC01.corp.example.com, ConnectionSucceeded True |
| `Get-Service klnagent, avp` on clients | Both Running |
| `gpresult /r /scope computer` on CL02 | GPO *SW - KSC Network Agent and KES Startup Install* applied |
| Task **Results** | *Completed successfully* (a reboot may be requested by KES) |

## 10. Expected Output

Representative output; wording differs between versions and languages.

```text
PS C:\Lab> .\Test-KscRemoteInstallReadiness.ps1 -ComputerName CL01.corp.example.com
Computer               IPv4       Tcp445 Tcp135 AdminShare ServiceControl NetworkAgent  KES
--------               ----       ------ ------ ---------- -------------- ------------  ---
CL01.corp.example.com  10.0.10.51   True   True       True           True not installed not installed
```

Representative `klnagchk` text (the parser reads these lines):

```text
Starting utility 'klnagchk'...
Checking command line options...OK
Initializing basic libraries...OK
Current device: CL01
Reading the settings...OK
Getting the connection settings...OK
        Administration Server address: 'KSC01.corp.example.com'
        Use SSL: 1
        Compress traffic: 1
        Numbers of the Administration Server SSL ports: '13000'
        Numbers of the Administration Server ports: '14000'
        Use proxy server: 0
        Administration Server certificate: available
        Open UDP port: 1
        Numbers of UDP ports: '15000'
        Synchronization interval (min): 15
Network Agent service 'klnagent' is running
Checking connection to Administration Server 'KSC01.corp.example.com'...OK
Stopping utility 'klnagchk'
```

```text
PS C:\Lab> .\Invoke-KlnagchkReport.ps1 | Format-List -Property * -Exclude RawOutput
ComputerName          : CL01
ServerAddress         : KSC01.corp.example.com
SslPort               : 13000
NonSslPort            : 14000
UseSsl                : 1
UseProxy              : 0
ServiceRunning        : True
ConnectionSucceeded   : True
ExpectedServerMatches : True
ExitCode              : 0
```

## 11. Troubleshooting Scenarios

### Fault A — Push fails: SMB blocked on the client

- **Break it:** on CL02 (not yet deployed) do *not* run the prerequisite script; target CL02 with the push task instead of the GPO.
- **Symptoms:** task result for CL02 reports it cannot connect to the device or to `ADMIN$`; CL01 succeeds.
- **Diagnose:** `.\Test-KscRemoteInstallReadiness.ps1 -ComputerName CL02.corp.example.com` → `Tcp445 False`, `Tcp135 False`; on CL02 `Get-NetFirewallRule -DisplayGroup 'File and Printer Sharing' | Where-Object Enabled -eq True` returns no SMB-In rule for the Domain profile.
- **Root cause:** Windows 11 blocks inbound SMB/RPC by default; the push method needs both.
- **Fix:** apply the prerequisite GPO (or the lab script) scoped to 10.0.100.20, re-run the task. Full ticket: [TS-KSC-002](../../../../troubleshooting/kaspersky/TS-KSC-002-remote-installation-fails-admin-share/README.md).

### Fault B — Agent installed with a wrong server address

- **Break it:** edit the Network Agent package, set the server address to `KSC1.corp.example.com` (typo), create a new stand-alone package and deploy it to CL02 with the GPO.
- **Symptoms:** `klnagent` runs on CL02, but CL02 never appears under *Workstations/HQ* as connected; it stays in *Unassigned devices* (found only by AD polling) without agent status.
- **Diagnose:** `.\Invoke-KlnagchkReport.ps1` → `ServerAddress KSC1.corp.example.com`, `ExpectedServerMatches False`, `ConnectionSucceeded False`; `Resolve-DnsName KSC1.corp.example.com` fails.
- **Root cause:** the package stores the server address; agents connect only to that name.
- **Fix:** correct the package. For already deployed agents use `klmover` from the Network Agent folder with the correct address (`klmover -address KSC01.corp.example.com`; check other switches in the help) or reinstall. See [TS-KSC-001](../../../../troubleshooting/kaspersky/TS-KSC-001-devices-not-connecting-port-13000/README.md).

### Fault C (optional) — Local account used for push

Use `CL01\Administrator` instead of `CORP\svc-ksc-install`: the task fails with
access denied because UAC remote restrictions filter local accounts. Keep the
domain account; do not set `LocalAccountTokenFilterPolicy`.

## 12. Final Solution

- AD: OUs `HQ/Workstations/Pilot`, group `GG-KSC-Installers` (member `svc-ksc-install`), local admin via GPO.
- KSC: AD polling enabled, groups `Workstations/HQ`, moving rule `HQ Workstations from AD`, remote installation task with `svc-ksc-install`.
- CL01: deployed by push; CL02: deployed by GPO startup wrapper from `\\DC01.corp.example.com\KSCDeploy$`.
- Both agents connect to `KSC01.corp.example.com:13000` over TLS; firewall rules on clients only accept SMB/RPC from 10.0.100.20.
- Scripts: [scripts/](scripts/) and router config [R1.cfg](configs/final/R1.cfg).

## 13. Lessons Learned

- Always open the Network Agent package and check the server address before mass deployment.
- Push installation is the fastest path but depends on client firewall and admin rights; GPO deployment is the fallback for devices that are offline or reboot rarely.
- Scope SMB/RPC exceptions to the Administration Server (and distribution points) — never to *Any*.
- `klnagchk` is the first tool for any "device not connected" call; capture its output in the ticket.
- For cloned images, follow Kaspersky's guidance for preparing a Network Agent in a reference image, or duplicated agent IDs will make devices overwrite each other.

## 14. Cleanup and Reset

1. Revert CL01, CL02, KSC01 and DC01 to the `ksc-lab-01-01-final` checkpoint (or the pre-lab checkpoint), and reset the GNS3 project if used.
2. Without checkpoints: in KSC delete the remote installation task, the moving rule and the groups `Workstations/HQ`; uninstall KES and Network Agent on CL01/CL02 with a *Uninstall application remotely* task (or locally, with the uninstall password if one was set).
3. On DC01: unlink and delete the deployment GPO (`Remove-GPO -Name <name used in Task 6>`), remove the deployment share created by `New-KscGpoDeploymentShare.ps1` (`Remove-SmbShare -Force`), and remove the client firewall/local-admin GPO settings added in Task 3.
4. Run `gpupdate /force` on CL01/CL02 and confirm with `Test-KscRemoteInstallReadiness.ps1` that the prerequisites are back to the baseline you want.
