# Lab 04-01 — Configure and Test KES for Windows Protection Components and Security Controls

**Scope:** Modern — KES for Windows 12.x managed by KSC 15.1; trial license (where Kaspersky products are available in your country). Some controls require higher license tiers — check your license.

| Item | Value |
|---|---|
| Lab ID | `ksc-lab-04-01-kes-protection-components` |
| Track / Module | Kaspersky — [04 Endpoint Protection Components](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — core implementation for this module |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | KSC 15.1 + KES for Windows with a learner-obtained Kaspersky trial licence; Windows Server and Windows 11 evaluations (free); Cisco IOSv — details in lab.yaml `requirements` |
| Exam mapping | Kaspersky official KES/KSC training — threat protection and security controls (no public exam code) |
| Validation status | Static review — scripts reviewed, not executed on a hypervisor |

## 1. Objective

- Configure the threat protection components and KSN Proxy in the KES policy.
- Configure the KES Firewall so that management traffic keeps working.
- Enable AMSI Protection and prove it with the AMSI test sample.
- Block removable storage with Device Control except for an approved group.
- Run Application Control in test mode and read the would-be-blocked report.
- Enable Adaptive Anomaly Control in smart mode.
- Diagnose a firewall policy that disconnects agents and an application wrongly blocked.

## 2. Scenario

The baseline policy from Lab 03-01 has all components switched on with defaults.
The security team now wants a documented configuration of each component, proof
that detections reach the console, removable drives blocked for normal users,
and a plan for application allow-listing without breaking the business.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Router between segments | Cisco IOSv 15.9 | 1 |
| DC01 | DC, DNS | Windows Server 2022/2025 | 1 |
| KSC01 | Administration Server, KSN Proxy | Windows Server 2022/2025 Desktop Experience | 1 |
| CL01 | KES test client (Network Agent + KES from Lab 02-01) | Windows 11 Enterprise | 1 |
| LAB-SW, LAB-CL | Segment switches | Hyper-V private virtual switch | 2 |

For the Device Control test attach a small virtual disk as a USB device
(VMware/VirtualBox USB pass-through of a stick, or a VHDX mounted on a
virtual USB controller where your hypervisor supports it). Hyper-V has no
virtual USB storage: use a physical USB stick passed through Enhanced Session
or skip that step and verify only the policy.

## 4. Topology

```mermaid
flowchart LR
    subgraph SRV["LAB-SW 10.0.100.0/24"]
        DC01["DC01 10.0.100.10"]
        KSC01["KSC01 10.0.100.20<br/>policy KES Baseline<br/>KSN Proxy"]
    end
    R1["R1<br/>Gi0/0 10.0.100.1<br/>Gi0/1 10.0.10.1"]
    subgraph CLI["LAB-CL 10.0.10.0/24"]
        CL01["CL01 10.0.10.51<br/>KES: FTP, WTP, FW, BD, EP, AMSI,<br/>Device/App Control, AAC"]
    end
    SRV --- R1 --- CLI
    CL01 -- "TCP 13000 agent<br/>(allowed in KES Firewall)" --> KSC01
    KSC01 -. "UDP 15000 sync request" .-> CL01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.100.1/24 | — | — | Server segment |
| R1 | GigabitEthernet0/1 | 10.0.10.1/24 | — | — | Client segment |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | DC, DNS |
| KSC01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Administration Server |
| CL01 | Ethernet | 10.0.10.51/24 | 10.0.10.1 | 10.0.100.10 | KES client |

## 6. VLAN Table

Not applicable — two untagged segments routed by R1.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing |
| [scripts/Get-KesProtectionStatus.ps1](scripts/Get-KesProtectionStatus.ps1) | CL01 | Services, Security Center, Defender mode, agent port reachability, USB disks |
| [scripts/New-KesDetectionTest.ps1](scripts/New-KesDetectionTest.ps1) | CL01 | EICAR and AMSI test detections |

## 8. Implementation Steps

### Task 1 — License check

KSC01 → *Kaspersky licenses* → open the trial key → functionality list. Note
whether Adaptive Anomaly Control, Application Control and encryption are
included. Skip any task your license does not cover.

### Task 2 — Threat protection and KSN Proxy

In `KES Baseline` (Module 03):

1. KSN: enable, use KSN Proxy (Administration Server properties → *KSN Proxy settings* must be enabled on KSC01).
2. File Threat Protection: recommended level, action *Disinfect; delete if disinfection fails*, locked.
3. Web Threat Protection: on, locked; *Encrypted connections scanning* on (KES installs its certificate in the Windows store; Firefox needs its enterprise roots policy).
4. Behavior Detection (action *block*), Exploit Prevention (*block*), Remediation Engine on, AMSI Protection on — all locked.

### Task 3 — KES Firewall with management rules

In *Firewall → Packet rules* add, **above** the default rules:

| Rule | Direction | Protocol / ports | Remote address | Action |
|---|---|---|---|---|
| KSC Network Agent to server | Outbound | TCP remote 13000 | 10.0.100.20 | Allow |
| KSC sync request | Inbound | UDP local 15000 | 10.0.100.20 | Allow |
| RDP from admin segment | Inbound | TCP local 3389 | 10.0.100.0/24 | Allow |

Save and force synchronization; run `.\Get-KesProtectionStatus.ps1` on CL01.

### Task 4 — Device Control

1. AD: `New-ADGroup GG-USB-Approved -GroupScope Global` on DC01.
2. Policy → *Device Control*: **Removable drives** → access *Depends on bus / rules*; rule 1: `GG-USB-Approved` read/write; rule 2: `Everyone` read-only (or *Block* for the kiosk profile).
3. Attach a USB disk on CL01 as a normal user and try to write a file.

### Task 5 — Application Control in test mode

1. Run the **Inventory** task on CL01 (Module 03 tasks).
2. Create a category `Remote admin tools (unapproved)` (for example by KL category or by the certificate of a tool you install for the test).
3. Policy → *Application Control*: mode **Deny list**, action **Test mode**, rule: category above → *Everyone* → deny.
4. Run the tool on CL01. Open the report *Applications prohibited in test mode*.

### Task 6 — Adaptive Anomaly Control

Enable it in the policy with default rules in **smart mode**. After a few days
of activity in a real environment, review the AAC report before switching rules
to *Block*. In the lab simply confirm the component state in device properties.

### Task 7 — Detection tests

```powershell
.\New-KesDetectionTest.ps1 -WhatIf
.\New-KesDetectionTest.ps1 -Test Eicar, Amsi
```

Check *Monitoring → Events → Critical / Recent events* in KSC.

## 9. Verification

| Check | Expected |
|---|---|
| `.\Get-KesProtectionStatus.ps1` | avp and klnagent Running; Kaspersky AV and firewall registered and enabled; Defender `Passive` or not running; TCP 13000 reachable |
| `.\New-KesDetectionTest.ps1` | EICAR Detected True, AMSI Detected True |
| KSC events | `Object detected` / `Object deleted` events for CL01 with the component name |
| USB write as normal user | Access denied; event *Operation with device blocked* |
| Application Control report | The tool listed as would-be-blocked; tool still runs (test mode) |
| CL01 properties → Applications → KES → Components | Listed components *Running* |

## 10. Expected Output

Representative output.

```text
PS C:\Lab> .\Get-KesProtectionStatus.ps1
=== Services ===
avp        Running
klnagent   Running

=== Windows Security Center ===
AntiVirusProduct  Kaspersky Endpoint Security for Windows (enabled=True, upToDate=True)
AntiVirusProduct  Windows Defender (enabled=False, upToDate=True)
FirewallProduct   Kaspersky Endpoint Security for Windows (enabled=True, upToDate=True)

=== Microsoft Defender ===
AMRunningMode: Passive  RealTimeProtectionEnabled: False
...
=== Administration Server reachability ===
TCP KSC01.corp.example.com:13000 reachable: True
```

```text
PS C:\Lab> .\New-KesDetectionTest.ps1
Test  Detected Detail
----  -------- ------
EICAR     True File removed after write
AMSI      True At line:1 char:1 ... This script contains malicious content and has been blocked by your antivirus software.
```

## 11. Troubleshooting Scenarios

### Fault A — KES Firewall cuts the agent

- **Break it:** delete the *KSC Network Agent to server* rule and add a top rule *Block outbound TCP to 10.0.100.0/24*. Force synchronization once more (the last sync before the cut).
- **Symptoms:** CL01 status in KSC turns to *not connected for a long time*; policy changes no longer arrive; local protection keeps working.
- **Diagnose:** on CL01 `.\Get-KesProtectionStatus.ps1` → `reachable: False`; `Test-NetConnection KSC01 -Port 13000` fails while `ping 10.0.100.20` may still succeed; klnagchk shows connection error; KES local *Reports → Firewall* shows blocked packets to 10.0.100.20:13000.
- **Root cause:** the KES Firewall packet rule blocks Network Agent traffic.
- **Fix:** because the policy cannot reach the device, fix the policy and then restore connectivity locally: temporarily disable the KES Firewall on CL01 from the local interface (needs the KES password set by policy) or use the KES command line on the device, let the agent synchronize, then re-enable. Lesson: always keep management rules at the top.

### Fault B — Approved application blocked

- **Break it:** switch Application Control from *Test mode* to *Apply rules* with a deny rule for a broad KL category that includes a business tool.
- **Symptoms:** users report that the tool does not start; message from KES that the launch is blocked.
- **Diagnose:** KSC events *Application startup prohibited* with the rule name; device-side KES report *Application Control*.
- **Root cause:** category too broad, enforced without test-mode review.
- **Fix:** return to test mode, narrow the category (certificate or hash), add an allow rule for the business tool, re-enforce after review.

## 12. Final Solution

| Area | Final configuration |
|---|---|
| Threat protection | FTP, WTP (with encrypted connections scanning), MTP, NTP, Behavior Detection, Exploit Prevention, Remediation Engine, AMSI — on and locked |
| KSN | Enabled through KSN Proxy on KSC01 |
| Firewall | Management rules (TCP 13000 out, UDP 15000 in, RDP from 10.0.100.0/24) above defaults |
| Device Control | Removable drives read-only for all, read/write for `GG-USB-Approved` |
| Application Control | Deny list, test mode, category `Remote admin tools (unapproved)` |
| Adaptive Anomaly Control | Smart mode |

Scripts: [scripts/](scripts/); router: [R1.cfg](configs/final/R1.cfg).

## 13. Lessons Learned

- Every component has a job; know which one blocked something before you add an exclusion.
- A firewall policy that blocks the agent cannot be fixed remotely — management rules first, then everything else.
- Controls (application, device, web, anomaly) are change projects: inventory, test mode, review, enforce.
- Use EICAR and AMSI samples, never real malware, to prove detections end to end.
- Licensing and regional builds decide which controls you can use; check before you promise a feature.

## 14. Cleanup and Reset

1. Revert CL01 and KSC01 to the checkpoint taken before the lab.
2. Without checkpoints: in the KES policy restore the component settings (policy *Revision history → Roll back* to the revision before this lab), delete the Firewall management rules and the Device Control exception group, switch Application Control back to off and disable Adaptive Anomaly Control smart mode if it was not used before.
3. In KSC delete the EICAR/AMSI detection objects from *Quarantine* and clear the lab events if you do not want them in reports.
4. On CL01 remove the test folder (`Remove-Item $env:PUBLIC\KesLabTest -Recurse`) and detach the test USB disk.
