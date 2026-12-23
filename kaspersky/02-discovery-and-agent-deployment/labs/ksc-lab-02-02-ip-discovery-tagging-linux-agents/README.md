# Lab 02-02 — IP Range Discovery, Auto-Tagging, Moving Rules and Remote Installation to a Linux Endpoint

**Scope:** Modern — KSC 15.1 for Windows (Web Console paths shown; the MMC console has the same objects), Network Agent for Linux 15.x and Kaspersky Endpoint Security for Linux 12.x. Menu names move between builds; confirm in the help for your version on <https://support.kaspersky.com/KSC/15.1/en-US/>.

| Item | Value |
|---|---|
| Lab ID | `ksc-lab-02-02-ip-discovery-tagging-linux-agents` |
| Track / Module | Kaspersky — [02 Discovery and Agent Deployment](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — second discovery method, rule-driven placement and a second OS family |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | KSC 15.1 with Network Agent for Linux and KES for Linux packages and a learner-obtained Kaspersky trial licence; Ubuntu Server (free); Windows Server and Windows 11 evaluations (free); Cisco IOSv — details in section 3 |
| Exam mapping | Kaspersky official KSC administration training — discovery, groups and deployment (no public exam code) |
| Validation status | Static review — scripts checked with shellcheck, nothing executed against a real KSC installation |

## 1. Objective

- Configure IP range polling for the client subnet and explain why devices appear with or without names.
- Find and fix missing reverse DNS records with a readiness script before polling.
- Create auto-tagging rules (`OS-Linux`, `OS-Windows`, `Net-HQ-Clients`) and ordered moving rules that place devices into `Workstations/HQ/Windows` and `Workstations/HQ/Linux`.
- Prepare an Ubuntu endpoint for SSH-based remote installation: deployment account, validated sudo drop-in, scoped ufw rules.
- Deploy Network Agent for Linux and KES for Linux with a remote installation task and verify with `klnagchk` and `kesl-control`.
- Diagnose three faults: missing sudo rights, a moving rule that never moves the device, and a device listed only by its IP address.

## 2. Scenario

AD polling (Lab 02-01) only finds domain-joined Windows computers. The
engineering team runs Ubuntu build hosts in the client network that are not in
AD, and the auditors found devices nobody knew about. Security asks for:
discovery of everything in `10.0.10.0/24`, automatic classification so that no
device stays in *Unassigned devices* for more than a day, and KES on the Linux
hosts — without a permanent root login on them.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| R1 | Router between segments | Cisco IOSv 15.9 | 1 / 512 MB | 1 |
| DC01 | DC, DNS with reverse zone `10.0.10.in-addr.arpa` | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| KSC01 | Administration Server (Labs 01-01, 02-01) | Windows Server 2022/2025 Desktop Experience | 4 / 8 GB | 1 |
| CL01, CL02 | Managed Windows clients | Windows 11 Enterprise | 2 / 4 GB | 2 |
| LNX01 | Linux endpoint (not domain-joined) | Ubuntu Server 22.04 LTS | 2 / 2 GB | 1 |
| LAB-SW, LAB-CL | Segment switches | Hyper-V private virtual switch | — | 2 |

Software and licences (official sources only, where Kaspersky products are available in your country):

- Network Agent for Linux and KES for Linux 12.x installation packages (download them in KSC: *Discovery & deployment → Deployment & assignment → Installation packages → Add → Create an installation package for a Kaspersky application*, or from the Kaspersky website) and the KES for Linux web plug-in.
- Your own Kaspersky **trial licence**; KES for Linux uses the same licence types as KES for Windows in the trial — confirm the licence covers Linux workstations/servers.
- Free: Ubuntu Server, Windows evaluations.

## 4. Topology

```mermaid
flowchart LR
    subgraph SRV["LAB-SW servers 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>DNS + reverse zones"]
        KSC01["KSC01 10.0.100.20<br/>IP range polling 10.0.10.50-70"]
    end
    R1["R1 IOSv<br/>Gi0/0 10.0.100.1<br/>Gi0/1 10.0.10.1"]
    subgraph CLI["LAB-CL clients 10.0.10.0/24"]
        CL01["CL01 .51 Windows 11"]
        CL02["CL02 .52 Windows 11"]
        LNX01["LNX01 .61 eth0<br/>Ubuntu, SSH 22 from KSC01 only"]
    end
    DC01 ---|"Gi0/0"| R1
    KSC01 ---|"Gi0/0"| R1
    R1 ---|"Gi0/1"| CL01
    R1 ---|"Gi0/1"| CL02
    R1 ---|"Gi0/1"| LNX01
    KSC01 -. "SSH 22 remote install" .-> LNX01
    LNX01 -. "TCP 13000 agent" .-> KSC01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.100.1/24 | — | — | Server segment |
| R1 | GigabitEthernet0/1 | 10.0.10.1/24 | — | — | Client segment |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | DC, DNS |
| KSC01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Administration Server |
| CL01 | Ethernet | 10.0.10.51/24 | 10.0.10.1 | 10.0.100.10 | Windows client |
| CL02 | Ethernet | 10.0.10.52/24 | 10.0.10.1 | 10.0.100.10 | Windows client |
| LNX01 | eth0 | 10.0.10.61/24 | 10.0.10.1 | 10.0.100.10 | Ubuntu endpoint, `lnx01.corp.example.com` (DNS record only, not domain-joined) |

## 6. VLAN Table

Not applicable — two untagged virtual switches routed by R1 (VLAN 100 SERVERS and VLAN 10 USERS in a physical design).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing between the segments |
| [scripts/Test-KscIpRangeDiscoveryReadiness.ps1](scripts/Test-KscIpRangeDiscoveryReadiness.ps1) | KSC01 | ICMP, PTR and forward-match check for each address in the polled range |
| [scripts/prepare-linux-remote-install.sh](scripts/prepare-linux-remote-install.sh) | LNX01 | Deployment account (interactive password), validated sudo drop-in, SSH, ufw scope; `--dry-run`, `--remove` |
| [scripts/check-linux-agent.sh](scripts/check-linux-agent.sh) | LNX01 | Read-only status: `klnagent64`, `kesl`, klnagchk, KES application info, TCP 13000 session |

## 8. Implementation Steps

### Task 1 — DNS records for every client

On DC01 create the reverse zone and the record for the non-domain host:

```powershell
Add-DnsServerPrimaryZone -NetworkId '10.0.10.0/24' -ReplicationScope Domain -ErrorAction SilentlyContinue
Add-DnsServerResourceRecordA -ZoneName corp.example.com -Name lnx01 -IPv4Address 10.0.10.61 -CreatePtr
```

Domain-joined Windows clients register their own PTR records only if DHCP/DNS
settings allow it; for static clients run `ipconfig /registerdns` on CL01 and CL02.

On KSC01 check what polling will see:

```powershell
.\Test-KscIpRangeDiscoveryReadiness.ps1 -Network 10.0.10 -First 50 -Last 70 | Format-Table -AutoSize
```

Every live device must show `OK`. Ubuntu answers ICMP by default; Windows 11
answers only if the *File and Printer Sharing (Echo Request - ICMPv4-In)* rule is
enabled for the domain profile (it was opened for KSC01 in Lab 02-01).

### Task 2 — IP range polling

1. Web Console: *Discovery & deployment → Discovery → IP ranges*. Add range `HQ-Clients` = `10.0.10.50–10.0.10.70` (or subnet `10.0.10.0/24`), enable polling, schedule every 4 hours.
2. Start polling now. After it completes, open *Unassigned devices*: LNX01 appears as `lnx01` (from the PTR record).
3. Compare with the AD polling results: LNX01 is found only by IP polling.

### Task 3 — Auto-tagging rules

*Assets (Devices) → Tags → Auto-tagging rules → Add*:

| Rule | Condition | Tag |
|---|---|---|
| `Linux devices` | Operating system type / name: Linux | `OS-Linux` |
| `Windows devices` | Operating system: Windows (any version) | `OS-Windows` |
| `HQ client network` | Network: IP address in range 10.0.10.0/24 | `Net-HQ-Clients` |

The OS condition can only be evaluated once the device reports its OS
(after Network Agent is installed); the network condition works from discovery
data. Check the condition names offered by your build.

### Task 4 — Groups and ordered moving rules

1. Create the groups `Workstations/HQ/Windows` and `Workstations/HQ/Linux`.
2. *Discovery & deployment → Deployment & assignment → Moving rules*, add in this order:

| # | Rule | Conditions | Target group | Options |
|---|---|---|---|---|
| 1 | `HQ Linux` | Tag `OS-Linux` **and** tag `Net-HQ-Clients` | `Workstations/HQ/Linux` | Run *once for each device*; apply to devices **not in administration groups** |
| 2 | `HQ Windows` | Tag `OS-Windows` **and** tag `Net-HQ-Clients` | `Workstations/HQ/Windows` | Same |
| 3 | `HQ unknown` | Network: IP range 10.0.10.0/24 | `Workstations/HQ` | Same |

Rules are evaluated in list order; the first matching rule moves the device.
Rule 3 is the catch-all so that discovered but unclassified devices leave
*Unassigned devices* and get the HQ baseline policy.

3. Move CL01 and CL02 (already in `Workstations/HQ` from Lab 02-01) into `Workstations/HQ/Windows` manually, or temporarily set rule 2 to apply to all devices and run it once — note which option you used and why.

### Task 5 — Prepare LNX01 for remote installation

On LNX01:

```bash
sudo ./prepare-linux-remote-install.sh --dry-run
sudo ./prepare-linux-remote-install.sh --user kscdeploy --ksc 10.0.100.20
```

The script asks for the `kscdeploy` password interactively. The sudo drop-in
grants full sudo without a password **for the duration of the deployment
only**: KSC runs the installers through SSH and sudo. Use the narrowest rights
that the help topic *Preparing a Linux device for remote installation* lists for
your version, and remove the drop-in afterwards (Task 7).

### Task 6 — Remote installation task

1. *Assets (Devices) → Tasks → Add*: application *Kaspersky Security Center*, task type **Install application remotely**, packages *Network Agent for Linux* and *Kaspersky Endpoint Security for Linux*, target LNX01 (from *Unassigned devices* or the group it was moved to by rule 3).
2. Connection: *Using operating system resources through Administration Server*; account: `kscdeploy` with its password typed in the task wizard (KSC stores it encrypted in the task; it is never written in this lab's files).
3. Start the task and watch the per-device results. After the agent connects, the auto-tagging rule adds `OS-Linux` and moving rule 1 moves LNX01 into `Workstations/HQ/Linux`.
4. On LNX01:

```bash
sudo ./check-linux-agent.sh KSC01.corp.example.com
```

### Task 7 — Remove the deployment rights

```bash
sudo ./prepare-linux-remote-install.sh --remove --user kscdeploy
sudo usermod -L kscdeploy
```

Later remote tasks (upgrade, uninstall) are delivered by Network Agent and do not need SSH.

## 9. Verification

| Command / view (where) | Proves |
|---|---|
| `Test-KscIpRangeDiscoveryReadiness.ps1` (KSC01) | Every live address has a matching PTR and answers ICMP |
| *Discovery → IP ranges* → range properties (KSC01) | Polling ran; last poll time and number of devices found |
| Device properties → *Tags* | CL01/CL02 have `OS-Windows`, `Net-HQ-Clients`; LNX01 has `OS-Linux`, `Net-HQ-Clients` |
| *Managed devices* tree | LNX01 in `Workstations/HQ/Linux`, CL01/CL02 in `Workstations/HQ/Windows`, *Unassigned devices* empty |
| Remote installation task → *Results* | Success for LNX01 |
| `sudo ./check-linux-agent.sh` (LNX01) | `klnagent64` and `kesl` active, klnagchk connection OK, KES product info, established session to 13000 |
| `sudo ufw status numbered` (LNX01) | SSH only from 10.0.100.20 (after Task 7: removed) |
| `sudo -l -U kscdeploy` (LNX01) | After Task 7: no sudo rights |

## 10. Expected Output

Representative output; wording differs between versions and languages.

```text
PS C:\Lab> .\Test-KscIpRangeDiscoveryReadiness.ps1 -Network 10.0.10 -First 50 -Last 70 | Format-Table -AutoSize
Address    IcmpReply PtrName                 ForwardOk Verdict
-------    --------- -------                 --------- -------
10.0.10.51      True CL01.corp.example.com        True OK
10.0.10.52      True CL02.corp.example.com        True OK
10.0.10.61      True lnx01.corp.example.com       True OK
```

```text
$ sudo ./check-linux-agent.sh KSC01.corp.example.com
=== Services ===
klnagent64   active
kesl         active
=== Name resolution ===
10.0.100.20     KSC01.corp.example.com
=== TCP sessions to port 13000 ===
0      0      10.0.10.61:51874      10.0.100.20:13000
=== klnagchk ===
...
        Administration Server address: 'KSC01.corp.example.com'
        Use SSL: 1
        Numbers of the Administration Server SSL ports: '13000'
...
Checking connection to Administration Server 'KSC01.corp.example.com'...OK
=== KES for Linux ===
Name:                       Kaspersky Endpoint Security for Linux
Version:                    12.x.x.xxxx
...
```

## 11. Troubleshooting Scenarios

### Fault A — Remote installation fails: no sudo rights

- **Break it:** `sudo ./prepare-linux-remote-install.sh --remove`, then rerun the remote installation task (uninstall the agent first if it is already installed).
- **Symptoms:** The task result for LNX01 reports a failure after the SSH connection was established (authentication works; the installer cannot run with elevated rights). The exact message differs by version.
- **Diagnose:** On LNX01 `sudo journalctl -u ssh --since "-15 min"` shows the `kscdeploy` logon; `sudo grep kscdeploy /var/log/auth.log` shows sudo refusals (`user NOT in sudoers` or a password prompt that never got an answer); `sudo -l -U kscdeploy` lists nothing.
- **Root cause:** Remote installation to Linux runs the package installation as root through sudo; the account can log on but cannot elevate non-interactively.
- **Fix:** Rerun `prepare-linux-remote-install.sh` (or grant the rights from the help topic), rerun the task, then remove the rights again.

### Fault B — Moving rule never moves LNX01

- **Break it:** Move rule 3 (`HQ unknown`) to the top of the list, then rediscover or reinstall LNX01.
- **Symptoms:** LNX01 ends up in `Workstations/HQ` instead of `Workstations/HQ/Linux` and stays there even after the `OS-Linux` tag appears.
- **Diagnose:** Rule order in the *Moving rules* list; rule 3 matches on the IP range immediately at discovery, before the agent reports the OS. All rules apply only to devices not in administration groups, so once LNX01 is in `Workstations/HQ` rule 1 no longer applies.
- **Root cause:** First match wins, and "devices not in groups" makes the first placement final.
- **Fix:** Restore the order (specific rules first, catch-all last). For LNX01 either move it manually or run rule 1 once with *apply to all devices* scoped by the tag.

### Fault C — Device shown only by its IP address

- **Break it:** On DC01 remove the PTR record: `Remove-DnsServerResourceRecord -ZoneName 10.10.0.in-addr.arpa -Name 61 -RRType Ptr -Force`; delete LNX01 from KSC and poll the range again before the agent is reinstalled.
- **Symptoms:** A new device `10.0.10.61` appears in *Unassigned devices* without a name; reports and moving rules based on names miss it.
- **Diagnose:** `Test-KscIpRangeDiscoveryReadiness.ps1` → `NO PTR - shown by IP only`; `Resolve-DnsName 10.0.10.61` fails.
- **Root cause:** IP range polling names devices through reverse DNS; without a PTR it only knows the address.
- **Fix:** Recreate the record (`Add-DnsServerResourceRecordPtr -ZoneName 10.10.0.in-addr.arpa -Name 61 -PtrDomainName lnx01.corp.example.com`) and poll again. Once Network Agent is installed, the device reports its own name regardless of DNS.

## 12. Final Solution

- IP range `HQ-Clients` (10.0.10.50–70) is polled every 4 hours; every live address has A and PTR records.
- Auto-tagging rules `OS-Linux`, `OS-Windows`, `Net-HQ-Clients`; ordered moving rules `HQ Linux` → `HQ Windows` → `HQ unknown` (catch-all).
- LNX01 runs Network Agent for Linux and KES for Linux, connected to `KSC01.corp.example.com:13000`, in `Workstations/HQ/Linux`.
- The deployment account `kscdeploy` is locked; its sudo drop-in and the SSH rule are removed.
- R1 routes the segments ([R1.cfg](configs/final/R1.cfg)).

## 13. Lessons Learned

- AD polling finds only what is in AD. IP range polling closes the gap but depends on DNS hygiene; fix PTR records before blaming KSC.
- Tags turn device facts (OS, network, software) into labels; moving rules turn labels into group placement, and group placement decides policies.
- Order moving rules from specific to generic. "Devices not in groups" makes the first placement sticky.
- Linux remote installation needs SSH plus elevation. Grant it for the deployment window only, scope SSH to the Administration Server, and remove it afterwards.

## 14. Cleanup and Reset

1. Revert KSC01, DC01, CL01, CL02 to the checkpoint taken before this lab (`ksc-lab-02-01-final`) and delete LNX01, or reset the GNS3 project.
2. Without checkpoints: uninstall KES for Linux and Network Agent from LNX01 with an *Uninstall application remotely* task; delete the IP range `HQ-Clients`, the three moving rules, the three auto-tagging rules and tags, and the groups `Workstations/HQ/Windows` and `Workstations/HQ/Linux` (move CL01/CL02 back to `Workstations/HQ` first).
3. On LNX01 (if kept): `sudo ./prepare-linux-remote-install.sh --remove`, `sudo userdel -r kscdeploy`, `sudo ufw delete allow from 10.0.100.0/24 to any port 15000 proto udp`.
4. On DC01: `Remove-DnsServerResourceRecord -ZoneName corp.example.com -Name lnx01 -RRType A -Force` and the PTR record `61` in `10.10.0.in-addr.arpa`.
