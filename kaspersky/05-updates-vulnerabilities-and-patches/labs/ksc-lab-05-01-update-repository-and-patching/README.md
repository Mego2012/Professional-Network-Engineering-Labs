# Lab 05-01 — KSC Update Repository, Distribution Point and Vulnerability Patching

**Scope:** Modern — KSC 15.1 for Windows, KES for Windows 12.x. Patch installation requires a license that includes vulnerability and patch management — check your license; with a license that lacks it, do Tasks 1–5 and only observe Task 6.

| Item | Value |
|---|---|
| Lab ID | `ksc-lab-05-01-update-repository-and-patching` |
| Track / Module | Kaspersky — [05 Updates, Vulnerabilities and Patches](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — core implementation for this module |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | KSC 15.1 + KES for Windows with a learner-obtained Kaspersky trial licence; Windows Server and Windows 11 evaluations (free); Cisco IOSv — details in lab.yaml `requirements` |
| Exam mapping | Kaspersky official KSC administration training — updates and systems management (no public exam code) |
| Validation status | Static review — scripts and R1 configuration reviewed, not executed on an emulator |

## 1. Objective

- Provide controlled Internet access for the Administration Server (R1 PAT, DNS forwarders).
- Configure the Administration Server Internet access settings and the repository download task.
- Configure the KES Update task with a primary (KSC) and fallback (Kaspersky servers) source.
- Make CL02 a distribution point for the client network location.
- Run a vulnerability scan and a pilot patch task with approved updates.
- Check which system controls Windows Update on clients.
- Diagnose a wrong proxy and a missing DNS forwarder.

## 2. Scenario

KES databases on the clients are several days old: the Quick Start Wizard
created the download task, but the lab has had no Internet path. The network
team now provides PAT through R1. The organisation plans a branch office, so the
team wants to prove the distribution-point design in the client segment first.
Management also asks whether KSC can replace manual patching of third-party
applications on a pilot group.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Router, PAT to the Internet | Cisco IOSv 15.9 | 1 |
| NAT1 | Internet access | GNS3 NAT cloud (or hypervisor NAT switch) | 1 |
| DC01 | DC, DNS with forwarders | Windows Server 2022/2025 | 1 |
| KSC01 | Administration Server, repository | Windows Server 2022/2025 Desktop Experience | 1 |
| CL01 | Pilot patch client | Windows 11 Enterprise | 1 |
| CL02 | Distribution point | Windows 11 Enterprise | 1 |
| LAB-SW, LAB-CL | Segment switches | Hyper-V private virtual switch | 2 |

## 4. Topology

```mermaid
flowchart LR
    NAT1(("NAT1<br/>Internet")) -- "Gi0/2 DHCP" --- R1["R1<br/>Gi0/0 10.0.100.1<br/>Gi0/1 10.0.10.1<br/>PAT"]
    subgraph SRV["LAB-SW 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>DNS forwarders"]
        KSC01["KSC01 10.0.100.20<br/>repository"]
    end
    subgraph CLI["LAB-CL 10.0.10.0/24 — network location 'Client LAN'"]
        CL02["CL02 10.0.10.52<br/>distribution point"]
        CL01["CL01 10.0.10.51<br/>pilot patch"]
    end
    R1 --- SRV
    R1 --- CLI
    KSC01 -- "updates once" --> CL02
    CL02 -- "updates" --> CL01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.100.1/24 | — | — | Server segment, NAT inside |
| R1 | GigabitEthernet0/1 | 10.0.10.1/24 | — | — | Client segment, NAT inside |
| R1 | GigabitEthernet0/2 | DHCP from NAT1 | DHCP default route | — | NAT outside |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | DC, DNS (forwarders = hypervisor/ISP resolver) |
| KSC01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Administration Server |
| CL01 | Ethernet | 10.0.10.51/24 | 10.0.10.1 | 10.0.100.10 | Pilot client |
| CL02 | Ethernet | 10.0.10.52/24 | 10.0.10.1 | 10.0.100.10 | Distribution point |

## 6. VLAN Table

Not applicable — untagged segments routed by R1.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing, PAT on Gi0/2 |
| [scripts/Test-KscUpdateSourceReachability.ps1](scripts/Test-KscUpdateSourceReachability.ps1) | KSC01 | DNS, TCP 443, HTTPS direct/via proxy, WinHTTP proxy |
| [scripts/Get-WindowsUpdateSourceState.ps1](scripts/Get-WindowsUpdateSourceState.ps1) | CL01, CL02 | Windows Update source and owner, recent updates |

## 8. Implementation Steps

### Task 1 — Internet path

1. Load [R1.cfg](configs/final/R1.cfg); check `show ip interface brief` (Gi0/2 has a DHCP address) and `show ip route` (default route learned from DHCP).
2. On DC01 add forwarders (the resolver offered by your NAT, for example the hypervisor gateway): `Add-DnsServerForwarder -IPAddress <resolver>`; test `Resolve-DnsName www.kaspersky.com`.
3. On KSC01: `.\Test-KscUpdateSourceReachability.ps1` → DNS resolves, `Tcp443Direct True`, `HTTP 200/30x/403` (any HTTP status proves the path; the root path may not serve content).

### Task 2 — Administration Server Internet access and download task

1. Administration Server properties → *Configure Internet access*: no proxy in the lab (production: proxy address, port, authentication, bypass local).
2. Open *Download updates to the Administration Server repository*: source *Kaspersky update servers*; schedule every 1 hour; enable *Copy downloaded updates to additional folders / distribution points* as offered by your version.
3. Run it now; watch the progress in task results.

### Task 3 — KES Update task

1. Edit the group task *Update* (Managed devices): sources 1) *Kaspersky Security Center*, 2) *Kaspersky update servers*.
2. Schedule: *After the Administration Server repository is updated*; randomize within 10 minutes.

### Task 4 — Distribution point

1. Administration Server properties → *Distribution points* → *Assign distribution points manually* → add CL02.
2. Scope: **network location** — create one for subnet `10.0.10.0/24` (or by group `Workstations/HQ` if your version offers only groups in this dialog).
3. Wait for CL02's Network Agent to synchronize; CL02 now downloads updates from KSC01 and serves CL01.

### Task 5 — Inventory and vulnerability scan

1. Check *Operations → Third-party applications → Applications registry* for CL01/CL02.
2. Run (or create) *Find vulnerabilities and required updates* for `Workstations`; then open *Software vulnerabilities*.

### Task 6 — Pilot patch task

1. Move CL01 to `Workstations/Pilot`.
2. Approve two updates (one Microsoft, one third-party if available) in *Software updates*.
3. Create *Install required updates and fix vulnerabilities* for `Workstations/Pilot`: approved updates only, severity High and Critical, allow reboot outside working hours.
4. Run and review results.

### Task 7 — Windows Update ownership

Run `.\Get-WindowsUpdateSourceState.ps1` on CL01. Decide (and write down) the
owner of Windows Update for this environment: KSC (via Network Agent policy)
or a WSUS/Windows Update for Business GPO — not both.

## 9. Verification

| Check | Expected |
|---|---|
| `show ip nat translations` (R1) | Translations for 10.0.100.20 to the Internet |
| `.\Test-KscUpdateSourceReachability.ps1` | DNS OK, HTTPS returns an HTTP status |
| Download task results | *Completed*; repository database date = today |
| Device properties CL01 → *Protection* | Databases date current |
| CL02 in *Distribution points* list | Listed with scope `10.0.10.0/24` |
| Software vulnerabilities | Entries for CL01/CL02 after the scan |
| Pilot patch task | Installed approved updates on CL01 (license permitting) |

## 10. Expected Output

Representative output.

```text
R1#show ip nat translations
Pro Inside global      Inside local       Outside local      Outside global
tcp 192.0.2.10:5011    10.0.100.20:50311  198.51.100.80:443  198.51.100.80:443
tcp 192.0.2.10:5012    10.0.100.20:50312  198.51.100.81:443  198.51.100.81:443
```

(Documentation addresses shown; the Gi0/2 address and remote addresses come from your NAT.)

```text
PS C:\Lab> .\Test-KscUpdateSourceReachability.ps1
=== WinHTTP proxy (system context) ===
Current WinHTTP proxy settings:
    Direct access (no proxy server).

Uri                                 Dns                          Tcp443Direct Https    Path
---                                 ---                          ------------ -----    ----
https://dnl-01.geo.kaspersky.com/   198.51.100.80,198.51.100.81          True HTTP 200 direct
```

```text
PS C:\Lab> .\Get-WindowsUpdateSourceState.ps1
=== Windows Update policy values ===
WUServer       :
WUStatusServer :
UseWUServer    :
NoAutoUpdate   :
AUOptions      :
Source         : Microsoft Update (no internal server)
```

## 11. Troubleshooting Scenarios

### Fault A — Wrong proxy in KSC

- **Break it:** in Administration Server Internet access settings, enable a proxy `10.0.100.99:3128` (does not exist). Run the download task.
- **Symptoms:** download task fails with a connection error to the update source; repository date stops advancing; later, devices show *databases out of date*.
- **Diagnose:** task results/event text; `.\Test-KscUpdateSourceReachability.ps1` → direct path works; `.\Test-KscUpdateSourceReachability.ps1 -ProxyUri http://10.0.100.99:3128` → error. The server is configured for a path that does not exist.
- **Root cause:** Administration Server proxy setting points to a non-existent proxy.
- **Fix:** correct or disable the proxy; rerun the task. Ticket: [TS-KSC-004](../../../../troubleshooting/kaspersky/TS-KSC-004-update-task-fails-proxy/README.md).

### Fault B — No DNS forwarder

- **Break it:** on DC01 remove the forwarders (`Get-DnsServerForwarder | Remove-DnsServerForwarder -Force`) and stop root-hint fallback for the test (`Set-DnsServerForwarder -UseRootHint $false`), then `Clear-DnsServerCache`.
- **Symptoms:** download fails; `Resolve-DnsName dnl-01.geo.kaspersky.com` fails on KSC01 while a TCP test to a known IP address on port 443 succeeds.
- **Diagnose:** test script shows `Dns FAILED`; `Get-DnsServerForwarder` on DC01 is empty.
- **Root cause:** internal DNS cannot resolve Internet names.
- **Fix:** re-add the forwarder (`Add-DnsServerForwarder`), restore `-UseRootHint $true` if that is your standard, `Clear-DnsServerCache` on DC01 and `Clear-DnsClientCache` on KSC01.

## 12. Final Solution

- R1 provides PAT ([R1.cfg](configs/final/R1.cfg)); DC01 forwards Internet DNS queries.
- KSC01 downloads updates hourly to its repository, no proxy in the lab.
- KES Update task: KSC first, Kaspersky update servers as fallback; after repository update, randomized.
- CL02 is the distribution point for the client network location.
- Vulnerability scan daily; pilot patch task for approved High/Critical updates on `Workstations/Pilot`.
- One documented owner for Windows Update.

## 13. Lessons Learned

- Most update failures are network failures: DNS, proxy, authentication — test the path before blaming KSC.
- Fallback sources keep mobile devices protected when they cannot reach the server.
- Distribution points by network location scale to branches without per-group maintenance.
- Patch management is a process (inventory → scan → approve → pilot → broad) and a license decision.
- Two systems controlling Windows Update cause unpredictable patching; choose one.

## 14. Cleanup and Reset

1. Revert KSC01, DC01, CL01 and CL02 to the pre-lab checkpoint and reset the GNS3 project (remove NAT1 if not needed).
2. Without checkpoints: remove the distribution point assignment of CL02 (Administration Server properties → *Distribution points*), delete the pilot patch task and update approvals, and restore the KES Update task sources to the policy defaults.
3. In Administration Server properties → *Configure Internet access* remove the lab proxy settings; on DC01 remove DNS forwarders added for the lab (`Remove-DnsServerForwarder`) if the server is reused.
4. On R1 remove NAT (`no ip nat inside source list NAT-INSIDE interface GigabitEthernet0/2 overload`) or reload the base config.
5. Updates already installed by the patch task stay on CL01; revert its checkpoint to undo them.
