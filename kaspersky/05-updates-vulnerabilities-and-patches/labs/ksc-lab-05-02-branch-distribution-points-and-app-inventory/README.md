# Lab 05-02 — Branch Distribution Point with Direct Downloads, Measured WAN Savings, Update Rollback and Application Inventory

**Scope:** Modern — KSC 15.1 for Windows, KES for Windows 12.x, Network Agent 15.x as distribution point. Task types and distribution point options ("Download updates to the repositories of distribution points", "Update rollback") are named as in the 15.1 help; confirm them for your build: <https://support.kaspersky.com/KSC/15.1/en-US/>.

| Item | Value |
|---|---|
| Lab ID | `ksc-lab-05-02-branch-distribution-points-and-app-inventory` |
| Track / Module | Kaspersky — [05 Updates, Vulnerabilities and Patches](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — multi-site update design with measurement, rollback and inventory reporting |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | KSC 15.1 + KES for Windows with a learner-obtained Kaspersky trial licence (Vulnerability and Patch Management tier for the inventory/vulnerability parts); Internet access through NAT; Windows Server and Windows 11 evaluations (free); Cisco IOSv — details in section 3 |
| Exam mapping | Kaspersky official KSC administration training — updates, distribution points, inventory (no public exam code) |
| Validation status | Static review — scripts and config reviewed, not executed against a real KSC installation |

## 1. Objective

- Design update distribution for a branch: network location, distribution point (DP) assignment, DP downloading updates directly from Kaspersky servers.
- Measure, not assume: show which source a branch client really uses (`Watch-KesUpdateSourceConnection.ps1`) and how many packets KSC01 sends over the branch link before and after the DP (R1 ACL counters).
- Practise an update rollback on a pilot device and confirm the database date.
- Use the Applications registry, an application category and vulnerability data to build an inventory report and reconcile it with a device-side export.

## 2. Scenario

Branch office BR1 joins the KSC01 deployment (no own server, unlike the
architecture in Lab 01-02). The WAN link is small; the network team wants proof
that daily database updates for BR1 do not cross it, and an answer to "what
software is installed in BR1, and which of it is vulnerable?" for the next
audit. Last month a faulty signature update caused problems at another
company; management wants a rehearsed rollback.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Router, PAT to the Internet, metered branch interface Gi0/3 | Cisco IOSv 15.9 | 1 |
| NAT1 | Internet access | GNS3 NAT cloud (or hypervisor NAT switch) | 1 |
| DC01 | DC, DNS with forwarders | Windows Server 2022/2025 | 1 |
| KSC01 | Administration Server, repository | Windows Server 2022/2025 Desktop Experience | 1 |
| CL01 | HQ client, rollback pilot | Windows 11 Enterprise | 1 |
| BR1-CL01 | Branch distribution point | Windows 11 Enterprise | 1 |
| BR1-CL02 | Branch client | Windows 11 Enterprise | 1 |
| LAB-SW, LAB-CL, BR1-CL | Segment switches | Hyper-V private virtual switch | 3 |

Software and licences: KSC 15.1 and KES for Windows 12.x from the official
Kaspersky website (where available) and your own **trial licence**; the
vulnerability and third-party patch features need a licence tier that includes
Vulnerability and Patch Management — confirm your trial. Windows evaluations
(free). Internet access through NAT for update downloads.

## 4. Topology

```mermaid
flowchart LR
    NAT1(("NAT1<br/>Internet"))
    subgraph SRV["LAB-SW servers 10.0.100.0/24"]
        DC01["DC01 10.0.100.10"]
        KSC01["KSC01 10.0.100.20<br/>repository"]
    end
    R1["R1 IOSv<br/>Gi0/0 10.0.100.1 | Gi0/1 10.0.10.1<br/>Gi0/2 DHCP NAT outside<br/>Gi0/3 10.1.10.1 BR1-METER out"]
    subgraph HQC["LAB-CL HQ clients 10.0.10.0/24"]
        CL01["CL01 .51 rollback pilot"]
    end
    subgraph BRC["BR1-CL branch 10.1.10.0/24"]
        DP["BR1-CL01 .51<br/>distribution point"]
        BCL["BR1-CL02 .52"]
    end
    SRV ---|"Gi0/0"| R1
    HQC ---|"Gi0/1"| R1
    R1 ---|"Gi0/2"| NAT1
    R1 ---|"Gi0/3 simulated WAN"| BRC
    DP -. "updates direct from Kaspersky servers via NAT" .-> NAT1
    BCL -. "TCP 13000 updates from DP" .-> DP
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.100.1/24 | — | — | Servers, NAT inside |
| R1 | GigabitEthernet0/1 | 10.0.10.1/24 | — | — | HQ clients, NAT inside |
| R1 | GigabitEthernet0/2 | DHCP from NAT1 | DHCP default route | — | NAT outside |
| R1 | GigabitEthernet0/3 | 10.1.10.1/24 | — | — | BR1 clients, NAT inside, ACL `BR1-METER` out |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | DC, DNS with forwarders |
| KSC01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Administration Server |
| CL01 | Ethernet | 10.0.10.51/24 | 10.0.10.1 | 10.0.100.10 | HQ client |
| BR1-CL01 | Ethernet | 10.1.10.51/24 | 10.1.10.1 | 10.0.100.10 | Distribution point |
| BR1-CL02 | Ethernet | 10.1.10.52/24 | 10.1.10.1 | 10.0.100.10 | Branch client |

## 6. VLAN Table

Not applicable — three untagged virtual switches routed by R1. In production BR1 would be site 1 (`10.1.10.0/24`, VLAN 10) per the [addressing standard](../../../../docs/conventions/ADDRESSING-STANDARD.md).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing, PAT for all three inside segments, ACL `BR1-METER` counting KSC01 → branch packets |
| [scripts/Watch-KesUpdateSourceConnection.ps1](scripts/Watch-KesUpdateSourceConnection.ps1) | BR1-CL02, CL01 | Samples Kaspersky process connections during an update and classifies the source |
| [scripts/Export-LocalSoftwareInventory.ps1](scripts/Export-LocalSoftwareInventory.ps1) | Any client | Device-side software list (CSV) to reconcile with the KSC Applications registry |

## 8. Implementation Steps

### Task 1 — Branch segment

1. Load [R1.cfg](configs/final/R1.cfg). Build BR1-CL01 and BR1-CL02 (addresses in section 5), join the domain, deploy Network Agent and KES (Lab 02-01 procedure), and create group `Workstations/BR1` with a moving rule by IP range `10.1.10.0/24`.
2. Check the Internet path from the branch (needed for direct DP downloads): `Test-NetConnection dnl-01.geo.kaspersky.com -Port 443` on BR1-CL01 (any Kaspersky update host name from the help works; the test proves DNS and the PAT path).

### Task 2 — Baseline measurement without a DP

1. On R1: `clear access-list counters BR1-METER`.
2. On BR1-CL02 start the sampler, then run the KES *Update* task for `Workstations/BR1` in KSC:

```powershell
.\Watch-KesUpdateSourceConnection.ps1 -DurationSeconds 180 -DistributionPointAddress 10.1.10.51
```

3. On R1: `show access-lists BR1-METER` — record the matches of the first two lines (packets from KSC01 to the branch). Repeat once for BR1-CL01. This is the cost per client without a DP.

### Task 3 — Network location and distribution point

1. Administration Server properties → *Distribution points* → *Manually assign distribution points* → **Add**: device BR1-CL01, scope **network location** `BR1` defined by subnet `10.1.10.0/24` (KSC 15.1 can scope a DP by group or by network location; prefer the location for branches so roaming devices use the DP of the site they are in).
2. DP properties: enable *Download updates from Kaspersky update servers* / *Use the update task to download updates to the repositories of distribution points*, diff files on, and *Run push server* off (not needed here). Create the task **Download updates to the repositories of distribution points** for BR1-CL01 if your build uses a task for this; schedule every 2 hours.
3. Wait until BR1-CL01's repository is filled (DP properties → status, or the task result).

### Task 4 — Measure again

Repeat Task 2 exactly (clear counters, sampler on BR1-CL02, update task, read
counters). Expected: the sampler shows `DistributionPoint` as the main source;
the KSC01 → branch packet count drops to agent synchronisation only. Write a
two-line result for the network team: packets before / after, per client.

### Task 5 — Update rollback drill

1. On CL01 note the database release date (KES interface → *Updates*, or device properties in KSC).
2. Create a KES task **Update rollback** (*Rollback of the last update*) for CL01 only. Run it.
3. Confirm in KSC that CL01's database date went back and that a *databases out of date* status may appear; then run the normal *Update* task and confirm the date moves forward again.
4. Document when you would roll back (vendor advisory, mass false positives after an update) and who decides.

### Task 6 — Application inventory and vulnerabilities

1. *Operations → Third-party applications → Applications registry*: filter by group `Workstations/BR1`. Open one application → *Devices* tab.
2. On BR1-CL02:

```powershell
.\Export-LocalSoftwareInventory.ps1 -Path C:\Lab\inventory-BR1-CL02.csv
```

Compare with the registry for BR1-CL02 (device properties → *Applications registry*). Explain every difference (per-user installs, updates, system components).
3. Create an application category `Remote access tools` (manual content: add any remote access client found in the registry, or a sample entry by name) and add it to an Application Control rule in **test** mode for `Workstations/BR1` — the category now feeds both inventory and control.
4. Run *Find vulnerabilities and required updates* for `Workstations/BR1`; open *Software vulnerabilities* and sort by severity. Generate the **Report on installed applications** (or the software inventory report of your build) and the **Report on vulnerabilities** for `Workstations/BR1`; export both as PDF/CSV for the audit.

## 9. Verification

| Command / view (where) | Proves |
|---|---|
| `show access-lists BR1-METER` (R1), before/after | KSC01 → branch packets for an update round drop after the DP |
| `Watch-KesUpdateSourceConnection.ps1` (BR1-CL02) | Main source `DistributionPoint` (10.1.10.51) after Task 3; `AdministrationServer` before |
| DP properties / task results (KSC01) | BR1-CL01 repository updated from Kaspersky servers |
| CL01 database date before/after rollback and update | Rollback and recovery worked |
| `Export-LocalSoftwareInventory.ps1` vs Applications registry | Inventory reconciled, differences explained |
| Reports on installed applications and vulnerabilities | Audit deliverables produced for `Workstations/BR1` |

## 10. Expected Output

Representative output; counts depend on update size and timing.

```text
R1#show access-lists BR1-METER          ! before the DP, after one update round of BR1-CL02
Extended IP access list BR1-METER
    10 permit tcp host 10.0.100.20 eq 13000 10.1.10.0 0.0.0.255 (18412 matches)
    20 permit ip host 10.0.100.20 10.1.10.0 0.0.0.255 (6 matches)
    30 permit ip any any (2290 matches)

R1#show access-lists BR1-METER          ! after the DP, same update round
Extended IP access list BR1-METER
    10 permit tcp host 10.0.100.20 eq 13000 10.1.10.0 0.0.0.255 (214 matches)
    20 permit ip host 10.0.100.20 10.1.10.0 0.0.0.255 (4 matches)
    30 permit ip any any (24877 matches)
```

Line 30 grows after the DP because the DP itself downloads from the Internet
through PAT and returns to the branch on Gi0/3. That traffic would use the
branch's local Internet breakout in a real network, not the HQ link.

```text
PS C:\Lab> .\Watch-KesUpdateSourceConnection.ps1 -DurationSeconds 180 -DistributionPointAddress 10.1.10.51
Sampling for 180 s - start the KES update task now.
RemoteAddress RemotePort Class                Samples
------------- ---------- -----                -------
10.1.10.51         13000 DistributionPoint        96
10.0.100.20        13000 AdministrationServer     11
```

## 11. Troubleshooting Scenarios

### Fault A — Branch clients still download from KSC01

- **Break it:** Scope the DP to group `Workstations/HQ` instead of the BR1 network location.
- **Symptoms:** Sampler on BR1-CL02 shows `AdministrationServer`; `BR1-METER` line 10 stays high.
- **Diagnose:** Administration Server properties → *Distribution points* → scope of BR1-CL01; device properties of BR1-CL02 → which DP it uses (Network Agent / connection details).
- **Root cause:** The DP serves only devices in its scope.
- **Fix:** Scope by the BR1 network location (or `Workstations/BR1`), synchronize the branch devices.

### Fault B — DP repository empty

- **Break it:** On R1 remove `permit 10.1.10.0 0.0.0.255` from `NAT-INSIDE`.
- **Symptoms:** DP download task fails; branch clients fall back to KSC01 (or report outdated databases, depending on settings).
- **Diagnose:** `Test-NetConnection <update host> -Port 443` from BR1-CL01 fails; `show ip nat translations` has no 10.1.10.51 entries.
- **Root cause:** The DP's direct-download design needs an Internet path from the branch.
- **Fix:** Restore the NAT ACL line (or switch the DP to download from the Administration Server and accept the WAN cost — a design decision, not a bug).

### Fault C — Inventory differs from the device

- **Break it:** Install a per-user application on BR1-CL02 (for example a portable tool registered under HKCU).
- **Symptoms:** `Export-LocalSoftwareInventory.ps1 -IncludeCurrentUser` lists it; the KSC Applications registry does not (or lists it only after the next inventory sync).
- **Diagnose:** Scope column `User`; time of the last inventory update in device properties.
- **Root cause:** Inventory is collected periodically and per-machine data is the main source.
- **Fix:** Document the limitation; combine with Application Control (allow-list) for real control; force synchronization for the latest data.

## 12. Final Solution

- R1: PAT for HQ and BR1, branch link Gi0/3 metered by `BR1-METER` ([R1.cfg](configs/final/R1.cfg)).
- BR1-CL01 is the DP for network location `BR1` (10.1.10.0/24) and downloads updates directly from Kaspersky servers every 2 hours; BR1 clients update from it.
- Measured result recorded (packets per update round before/after).
- Update rollback rehearsed on CL01; procedure and decision owner documented.
- Inventory and vulnerability reports for `Workstations/BR1` exported; category `Remote access tools` in Application Control test mode.

## 13. Lessons Learned

- A DP only helps the devices in its scope; scope branches by network location.
- Measure update traffic at the WAN edge; counters settle design debates faster than opinions.
- Direct DP downloads move the cost from the WAN to the branch Internet link — choose consciously.
- Rollback is a normal operational tool; rehearse it before you need it.
- Inventory is periodic and has blind spots (per-user installs); combine it with Application Control.

## 14. Cleanup and Reset

1. Revert all VMs to the pre-lab checkpoints and delete BR1-CL01/BR1-CL02, or reset the GNS3 project.
2. Without checkpoints: remove the DP assignment of BR1-CL01 and the network location `BR1`, delete the DP download task, the rollback task, the category `Remote access tools` and its Application Control rule; delete the BR1 devices, group and moving rule.
3. Run the normal *Update* task on CL01 so its databases are current again.
4. On R1 load the [Lab 05-01 configuration](../ksc-lab-05-01-update-repository-and-patching/configs/final/R1.cfg) or `clear access-list counters BR1-METER` if you keep the branch.
5. Delete exported CSV/PDF reports that contain inventory data when the exercise is finished.
