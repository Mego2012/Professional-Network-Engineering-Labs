# Lab 01-01 — Install Kaspersky Security Center 15.1 Administration Server with SQL Server Express

**Scope:** Modern — KSC 15.1 for Windows (Update 2, build 15.1.0.22239 at the time of writing) on Windows Server 2022/2025. Confirm the current build on <https://support.kaspersky.com>.

| Item | Value |
|---|---|
| Lab ID | `ksc-lab-01-01-administration-server-install` |
| Track / Module | Kaspersky — [01 Architecture and Deployment](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — core implementation for this module |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | KSC 15.1 + KES for Windows with a learner-obtained Kaspersky trial licence; Windows Server and Windows 11 evaluations (free); Cisco IOSv — details in lab.yaml `requirements` |
| Exam mapping | Kaspersky official KSC administration training — architecture and installation (no public exam code) |
| Validation status | Static review — scripts reviewed, not executed on a hypervisor |

## 1. Objective

- Prepare a domain-joined Windows Server (KSC01) for KSC: static IP, DNS, data disk, SQL Server Express named instance.
- Create dedicated AD accounts for the Administration Server service and for remote installation, and an admin group for KSC.
- Create explicit, auditable firewall rules for the KSC ports with PowerShell.
- Install the Administration Server (custom installation), the Administration Console and the KSC Web Console.
- Complete the Quick Start Wizard with a trial license and verify services, listening ports, database and client reachability.
- Diagnose two deliberately introduced faults: a stopped SQL instance and a blocked agent port.

## 2. Scenario

Corp (`corp.example.com`) wants to replace unmanaged, locally configured
antivirus with centrally managed Kaspersky Endpoint Security. The security team
has approved a single Administration Server in the HQ server segment
(10.0.100.0/24). About 150 Windows 11 clients sit in the client segment
(10.0.10.0/24) behind router R1. The budget allows SQL Server Express for the
pilot; the team must document the ports for the network team and prove that a
client in the client segment can reach the server before agents are deployed
in Lab 02-01.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| R1 | Router between segments | Cisco IOSv 15.9 | 1 / 512 MB | 1 |
| DC01 | Domain controller and DNS for `corp.example.com` | Windows Server 2022/2025 (from [win-lab-02-01](../../../../windows-server/02-active-directory/01-adds-deployment/labs/win-lab-02-01-first-domain-controller/README.md)) | 2 / 4 GB / 60 GB | 1 |
| KSC01 | Administration Server, SQL Server Express, Web Console | Windows Server 2022/2025 Desktop Experience | 4 / 8 GB / 80 GB C: + 60 GB D: | 1 |
| CL01 | Test client | Windows 11 Enterprise (evaluation) | 2 / 4 GB / 64 GB | 1 |
| LAB-SW | Server segment switch | Hyper-V private virtual switch | — | 1 |
| LAB-CL | Client segment switch | Hyper-V private virtual switch | — | 1 |

Software to download in advance (official sources only): KSC 15.1 full
distribution package, KSC Web Console installer (if not bundled), KES for
Windows management plug-in, a supported SQL Server Express version, and a
trial license key from the Kaspersky website — where Kaspersky products are
available in your country.

## 4. Topology

```mermaid
flowchart LR
    subgraph SRV["LAB-SW — servers 10.0.100.0/24"]
        DC01["DC01<br/>10.0.100.10<br/>AD DS, DNS"]
        KSC01["KSC01<br/>10.0.100.20<br/>Administration Server<br/>SQL Express KSCSQL, Web Console :8080"]
    end
    R1["R1 IOSv<br/>Gi0/0 10.0.100.1<br/>Gi0/1 10.0.10.1"]
    subgraph CLI["LAB-CL — clients 10.0.10.0/24"]
        CL01["CL01<br/>10.0.10.51"]
    end
    DC01 --- R1
    KSC01 --- R1
    R1 --- CL01
    CL01 -. "TCP 13000 test" .-> KSC01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.100.1/24 | — | — | Server segment |
| R1 | GigabitEthernet0/1 | 10.0.10.1/24 | — | — | Client segment |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | DC, DNS |
| KSC01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Administration Server |
| CL01 | Ethernet | 10.0.10.51/24 | 10.0.10.1 | 10.0.100.10 | Test client |

## 6. VLAN Table

Not applicable — each segment is a separate untagged virtual switch; R1 routes between them. In a physical network the segments would be VLAN 100 (SERVERS) and VLAN 10 (USERS) per the [addressing standard](../../../../docs/conventions/ADDRESSING-STANDARD.md).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing between the two segments |
| [scripts/Test-KscServerPrerequisite.ps1](scripts/Test-KscServerPrerequisite.ps1) | KSC01 | Read-only pre-install checks (OS, domain, static IP, disk, SQL, DNS, port conflicts) |
| [scripts/Set-KscServerFirewallRule.ps1](scripts/Set-KscServerFirewallRule.ps1) | KSC01 | Explicit firewall rules for KSC ports (`-WhatIf` supported) |
| [scripts/Test-KscServerInstallation.ps1](scripts/Test-KscServerInstallation.ps1) | KSC01 | Read-only post-install check (services, ports, firewall, database size) |

## 8. Implementation Steps

### Task 1 — Base network and domain

1. Build DC01 as in win-lab-02-01 (forest `corp.example.com`). Load [R1.cfg](configs/final/R1.cfg) on R1.
2. On KSC01 set the address and join the domain:

```powershell
New-NetIPAddress -InterfaceAlias Ethernet -IPAddress 10.0.100.20 -PrefixLength 24 -DefaultGateway 10.0.100.1
Set-DnsClientServerAddress -InterfaceAlias Ethernet -ServerAddresses 10.0.100.10
Rename-Computer -NewName KSC01
Add-Computer -DomainName corp.example.com -Credential (Get-Credential CORP\Administrator) -Restart
```

3. On CL01 configure 10.0.10.51/24, gateway 10.0.10.1, DNS 10.0.100.10 and join the domain the same way.

### Task 2 — Accounts and groups (on DC01)

```powershell
New-ADOrganizationalUnit -Name 'Service Accounts' -Path 'DC=corp,DC=example,DC=com'
$ou = 'OU=Service Accounts,DC=corp,DC=example,DC=com'
foreach ($n in 'svc-ksc', 'svc-ksc-install') {
    New-ADUser -Name $n -SamAccountName $n -Path $ou -Enabled $true `
        -AccountPassword (Read-Host "Password for $n" -AsSecureString) -PasswordNeverExpires $true
}
New-ADGroup -Name 'GG-KSC-Admins' -GroupScope Global -GroupCategory Security -Path $ou
Add-ADGroupMember -Identity 'GG-KSC-Admins' -Members 'Administrator'
```

`svc-ksc` runs the Administration Server; `svc-ksc-install` is used later by
remote installation tasks (local admin on clients only, via GPO in Lab 02-01).

### Task 3 — Data disk and SQL Server Express

1. Initialise the second disk as `D:` (`Initialize-Disk`, `New-Partition -AssignDriveLetter -UseMaximumSize`, `Format-Volume -FileSystem NTFS`).
2. Install a SQL Server Express version listed as supported for KSC 15.1, named instance `KSCSQL`, Windows authentication, and add `CORP\svc-ksc` and `CORP\GG-KSC-Admins` as needed per the help article on DBMS accounts.
3. Run the prerequisite check and fix every failed line:

```powershell
.\Test-KscServerPrerequisite.ps1 -SqlInstanceName KSCSQL -SharedFolderDrive D
```

### Task 4 — Firewall rules

```powershell
.\Set-KscServerFirewallRule.ps1 -IncludeOpenApi -IncludeWebConsole -WhatIf   # review
.\Set-KscServerFirewallRule.ps1 -IncludeOpenApi -IncludeWebConsole
```

The Open API rule (13299) is only needed when the Web Console runs on another
host or when you automate KSC; here the Web Console is local, but the rule is
kept for later automation exercises and restricted to the server segment.

### Task 5 — Install the Administration Server

1. Run the KSC 15.1 setup as a member of `GG-KSC-Admins` with local admin rights.
2. Choose **Custom installation**. Keep the Administration Console component selected.
3. Network size: *100 to 1,000 devices*.
4. Database: **Microsoft SQL Server**, server `KSC01\KSCSQL`, database name `KAV` (default), **Windows authentication**.
5. Service account: select the domain account `CORP\svc-ksc`.
6. Shared folder: create `D:\KLSHARE`, share name `KLSHARE`.
7. Ports: keep 13000 (TLS) and 14000; do not change unless a conflict was reported in Task 3.
8. Server address: the FQDN `KSC01.corp.example.com` — agents store this name, so it must stay resolvable for the life of the server.

### Task 6 — Web Console and Quick Start Wizard

1. Install the KSC Web Console; select port 8080, the Administration Server `KSC01.corp.example.com` port 13299, and a certificate (self-signed for the lab).
2. Open the Administration Console. The **Quick Start Wizard** starts: add the trial key, choose KSN participation according to your policy, configure email notifications (optional), let it create the *Download updates to the Administration Server repository* task and the default KES policy.
3. Install the KES for Windows management plug-in of the version you will deploy, then the matching web plug-in in the Web Console.
4. In Administration Server properties → **Security**, add `CORP\GG-KSC-Admins` with the *Main administrator* role and remove individual user entries.

### Task 7 — Verify reachability from the client segment

On CL01:

```powershell
Test-NetConnection KSC01.corp.example.com -Port 13000
Test-NetConnection KSC01.corp.example.com -Port 13291   # expected to FAIL: console scope is 10.0.100.0/24
```

## 9. Verification

| Command (where) | Proves |
|---|---|
| `.\Test-KscServerInstallation.ps1` (KSC01) | `kladminserver` and `klnagent` running; 13000/13291/13299/8080 listening; firewall group present; database size |
| `Get-NetFirewallRule -Group 'Kaspersky Security Center'` (KSC01) | Explicit rules exist |
| `Test-NetConnection KSC01 -Port 13000` (CL01) | Client segment reaches the agent port through R1 |
| `& 'C:\Program Files (x86)\Kaspersky Lab\NetworkAgent\klnagchk.exe'` (KSC01) | The server's own Network Agent is connected to the server |
| Browser `https://KSC01.corp.example.com:8080` | Web Console login works with a `GG-KSC-Admins` account |
| `show ip interface brief` (R1) | Both segments up |

## 10. Expected Output

Representative output; names and numbers vary by build.

```text
PS C:\Lab> .\Test-KscServerInstallation.ps1 -SkipDatabase
=== Services ===
Name          DisplayName                                   Status  StartType
----          -----------                                   ------  ---------
kladminserver Kaspersky Security Center Administration Server Running Automatic
klnagent      Kaspersky Security Center Network Agent       Running Automatic

=== Listening ports ===
 Port Listening Process
 ---- --------- -------
13000      True klserver
13291      True klserver
13299      True klserver
 8060     False
 8061     False
 8080      True node
```

```text
PS C:\> Test-NetConnection KSC01.corp.example.com -Port 13000
ComputerName     : KSC01.corp.example.com
RemoteAddress    : 10.0.100.20
RemotePort       : 13000
InterfaceAlias   : Ethernet
SourceAddress    : 10.0.10.51
TcpTestSucceeded : True
```

```text
R1#show ip interface brief
Interface              IP-Address      OK? Method Status                Protocol
GigabitEthernet0/0     10.0.100.1      YES NVRAM  up                    up
GigabitEthernet0/1     10.0.10.1       YES NVRAM  up                    up
GigabitEthernet0/2     unassigned      YES NVRAM  administratively down down
GigabitEthernet0/3     unassigned      YES NVRAM  administratively down down
```

Process names in the port table are illustrative; use the `Process` column to
learn which KSC binary owns each port in your build. Ports 8060/8061 listen only
once installation packages are published (Module 02), so `False` is normal here.

## 11. Troubleshooting Scenarios

### Fault A — SQL instance stopped

- **Break it:** `Stop-Service 'MSSQL$KSCSQL' -Force` on KSC01, then restart `kladminserver`.
- **Symptoms:** The Administration Console reports that it cannot connect to the Administration Server; `kladminserver` stops shortly after start or keeps restarting; the Windows Application log shows Administration Server errors about the database connection.
- **Diagnose:** `Get-Service kladminserver, 'MSSQL$KSCSQL'`; `Get-WinEvent -LogName Application -MaxEvents 30 | Where-Object ProviderName -match 'Kaspersky|MSSQL'`; `.\Test-KscServerInstallation.ps1` (database section fails).
- **Root cause:** The Administration Server cannot open its database; it cannot run without it.
- **Fix:** `Set-Service 'MSSQL$KSCSQL' -StartupType Automatic; Start-Service 'MSSQL$KSCSQL'; Start-Service kladminserver`. In production also check the SQL error log for the reason (disk full, 10 GB Express limit — see [TS-KSC-005](../../../../troubleshooting/kaspersky/TS-KSC-005-sql-express-database-full/README.md)).

### Fault B — Agent port blocked

- **Break it:** `Disable-NetFirewallRule -DisplayName 'KSC - Network Agent TLS (TCP 13000)'` and, if setup created its own rule, disable that too (`Get-NetFirewallRule | Where-Object { ($_ | Get-NetFirewallPortFilter).LocalPort -eq 13000 }`).
- **Symptoms:** From CL01 `Test-NetConnection KSC01 -Port 13000` returns `TcpTestSucceeded : False` while `ping KSC01` works; later in Lab 02-01, agents install but the devices never become *managed*.
- **Diagnose:** On KSC01, `Get-NetTCPConnection -LocalPort 13000 -State Listen` (service listens), then `Get-NetFirewallRule` for port 13000 (rule disabled); on R1 confirm routing is not the cause (`show ip route`).
- **Root cause:** Host firewall drops inbound TCP 13000.
- **Fix:** `.\Set-KscServerFirewallRule.ps1` re-enables/recreates the rule. See [TS-KSC-001](../../../../troubleshooting/kaspersky/TS-KSC-001-devices-not-connecting-port-13000/README.md) for the full ticket.

### Fault C (optional) — Wrong server address at install

Install with the server address `KSC01` (short name) and later rename DNS
suffixes: agents in another DNS suffix search list cannot resolve it. Always
use a stable FQDN (or a DNS alias such as `ksc.corp.example.com`) — changing
it later requires reconfiguring every agent with `klmover` (Module 06).

## 12. Final Solution

- R1 routes 10.0.100.0/24 and 10.0.10.0/24 ([R1.cfg](configs/final/R1.cfg)).
- KSC01 (10.0.100.20) is a domain member with SQL Server Express instance `KSCSQL`, database `KAV`, Administration Server running as `CORP\svc-ksc`, shared folder `D:\KLSHARE`.
- Explicit firewall group *Kaspersky Security Center*: TCP/UDP 13000 from both segments, TCP 13291/13299/8080 from the server segment only.
- Web Console on `https://KSC01.corp.example.com:8080`; KSC administrators are the AD group `GG-KSC-Admins`.
- Quick Start Wizard completed: trial license, update download task, default KES policy.

## 13. Lessons Learned

- Write down the server address (FQDN) agents will use before installing; it is the hardest thing to change later.
- SQL Server Express is a pilot choice. Plan the migration path (backup/restore with `klbackup` to a server using a full SQL edition) before the pilot grows.
- Explicit firewall rules with narrow remote scopes document intent and survive GPO firewall settings that ignore local rules.
- Keep management plug-ins aligned with the KES version you deploy; mismatches are a common cause of "missing" policy settings.
- Treat `svc-ksc-install` as sensitive: it will be stored in tasks and used on every client.

## 14. Cleanup and Reset

1. Revert DC01, KSC01 and CL01 to the checkpoint taken before the lab (or delete the VMs) and delete/reset the GNS3 project; on R1 `write erase` and `reload` if the router is shared.
2. Without checkpoints, on KSC01: uninstall the KSC Web Console, Kaspersky Security Center Administration Server and Network Agent from *Settings → Apps*, then `Remove-NetFirewallRule -Group 'Kaspersky Security Center'`, drop the `KAV` database (`sqlcmd -S .\KSCSQL -E -Q "DROP DATABASE KAV"`), remove the `KLSHARE` share (`Remove-SmbShare -Name KLSHARE -Force`) and folder `D:\KLSHARE`.
3. On DC01 remove the lab accounts and group if nothing else uses them: `Remove-ADUser svc-ksc`, `Remove-ADUser svc-ksc-install`, `Remove-ADGroup GG-KSC-Admins`.
4. The trial licence stays bound to this installation; do not reuse a trial key on another installation if the licence terms forbid it.
5. Later labs in this track build on KSC01: keep a checkpoint named `ksc-lab-01-01-final` if you continue.
