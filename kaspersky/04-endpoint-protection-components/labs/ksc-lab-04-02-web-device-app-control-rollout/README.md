# Lab 04-02 — Security Controls Rollout: Web Control Rules, Firewall Application Rules, Device Control Trusted Devices and Application Control Allow-List

**Scope:** Modern — KSC 15.1 for Windows with KES for Windows 12.x. Section and option names follow the KES 12 policy in the Web Console; they move between KES releases, so confirm them in the KES for Windows help: <https://support.kaspersky.com/KESWin/>.

| Item | Value |
|---|---|
| Lab ID | `ksc-lab-04-02-web-device-app-control-rollout` |
| Track / Module | Kaspersky — [04 Endpoint Protection Components](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — moving controls from test mode to production with exceptions and evidence |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | KSC 15.1 + KES for Windows with a learner-obtained Kaspersky trial licence that includes the security controls; Windows Server and Windows 11 evaluations (free); optional USB storage; Cisco IOSv — details in section 3 |
| Exam mapping | Kaspersky official KES for Windows training — security controls (no public exam code) |
| Validation status | Static review — scripts reviewed, not executed against a real KSC/KES installation |

## 1. Objective

- Create Web Control rules by URL address with an allow-before-block order, and test them against a lab web site.
- Separate Web Control from the KES **Firewall**: create an application network rule that blocks one program (`curl.exe`) from the test site while others still work, and keep Network Threat Protection on.
- Configure Device Control with a **trusted device** (by instance ID) and document the temporary-access procedure.
- Build an Application Control **allow-list** from a reference device category, run it in test mode, read the report, then enforce it.
- Prove each control from the client with `Test-KesSecurityControl.ps1` and from KSC events.

## 2. Scenario

Lab 04-01 left Application Control in test mode and a blanket USB block. The
business now asks for production rules:

- Staff may use the intranet but not the internal "social" board during working hours, and downloads from the file site are allowed only through the browser (scripted downloads by `curl.exe` were used to pull tools).
- One encrypted USB stick per department is allowed; everything else stays blocked.
- Only software installed on the approved reference image may run on workstations. New tools need a request.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Router between segments | Cisco IOSv 15.9 | 1 |
| DC01 | DC, DNS, lab HTTP site on TCP 8088 | Windows Server 2022/2025 | 1 |
| KSC01 | Administration Server | Windows Server 2022/2025 Desktop Experience | 1 |
| CL01 | KES client and reference device | Windows 11 Enterprise | 1 |
| LAB-SW, LAB-CL | Segment switches | Hyper-V private virtual switch | 2 |

Software and licences: KSC 15.1 and KES for Windows 12.x from the official
Kaspersky website (where available) with your own **trial licence** — Web,
Device and Application Control belong to the higher KES editions, so confirm
your trial includes them. Windows evaluations (free). Optional USB storage
(VMware/VirtualBox USB pass-through; Hyper-V has none — then verify Device
Control from the policy and events only).

## 4. Topology

```mermaid
flowchart LR
    subgraph SRV["LAB-SW servers 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>DNS: intranet, social, files<br/>HTTP test site TCP 8088"]
        KSC01["KSC01 10.0.100.20<br/>KES policy: Web, Device, App Control, Firewall"]
    end
    R1["R1 IOSv<br/>Gi0/0 10.0.100.1<br/>Gi0/1 10.0.10.1"]
    subgraph CLI["LAB-CL clients 10.0.10.0/24"]
        CL01["CL01 10.0.10.51<br/>reference device<br/>USB stick (optional)"]
    end
    SRV ---|"Gi0/0"| R1
    R1 ---|"Gi0/1"| CLI
    CL01 -. "HTTP 8088 (browser, PowerShell, curl.exe)" .-> DC01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.100.1/24 | — | — | Server segment |
| R1 | GigabitEthernet0/1 | 10.0.10.1/24 | — | — | Client segment |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | DC, DNS, test site (`intranet`, `social`, `files`.corp.example.com → 10.0.100.10) |
| KSC01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Administration Server |
| CL01 | Ethernet | 10.0.10.51/24 | 10.0.10.1 | 10.0.100.10 | KES client |

## 6. VLAN Table

Not applicable — two untagged virtual switches routed by R1 (VLAN 100 SERVERS and VLAN 10 USERS in a physical design).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing between the segments |
| [scripts/Start-LabWebControlTestSite.ps1](scripts/Start-LabWebControlTestSite.ps1) | DC01 | HttpListener test site on TCP 8088 for several host names; temporary firewall rule |
| [scripts/Test-KesSecurityControl.ps1](scripts/Test-KesSecurityControl.ps1) | CL01 | Probes: URL through PowerShell and curl.exe, unknown compiled executable, removable device instance IDs |

## 8. Implementation Steps

### Task 1 — Lab web site

On DC01:

```powershell
foreach ($n in 'intranet', 'social', 'files') {
    Add-DnsServerResourceRecordA -ZoneName corp.example.com -Name $n -IPv4Address 10.0.100.10
}
.\Start-LabWebControlTestSite.ps1 -DurationSeconds 7200
```

On CL01, before any rule:

```powershell
.\Test-KesSecurityControl.ps1 -Probe Web | Format-Table -AutoSize
```

All three URLs return `HTTP 200` / `200` with both programs.

### Task 2 — Web Control rules

In the KES policy for `Workstations/HQ` (from Module 03) → *Security Controls → Web Control*: enable, then rules in this order:

| # | Rule | Addresses | Action | Schedule |
|---|---|---|---|---|
| 1 | `Allow intranet` | `http://intranet.corp.example.com:8088/*` | Allow | Always |
| 2 | `Block social in work hours` | `http://social.corp.example.com:8088/*` | Block | Work hours (Mon–Fri 08:00–18:00, create the schedule) |

Keep the default action *Allow* for everything else (this lab does not test
content categories: they need the KSN cloud and real Internet sites). Enable
logging of blocked pages. Lock the Web Control section. Force synchronization
and rerun the Web probe: `social` is blocked for **both** PowerShell and curl.exe
during work hours.

### Task 3 — Firewall application rule and Network Threat Protection

1. Same policy → *Essential Threat Protection → Firewall → Application rules* (or *Network rules* for an application, depending on the build): add a rule for `%SystemRoot%\System32\curl.exe`: **Block**, remote address `10.0.100.10`, remote port `8088`, direction outbound, logging on.
2. Keep the management rules from Lab 04-01 (TCP 13000 to KSC01, UDP 15000 from KSC01) at the top.
3. Check that *Network Threat Protection* is on and locked.
4. Rerun the Web probe: `files` works with PowerShell (`HTTP 200`) but fails with curl.exe (`000` and a connection error). Web Control would block all programs; the firewall rule blocks only the named program.

### Task 4 — Device Control with trusted devices

1. Attach the department USB stick to CL01 and read its instance ID:

```powershell
.\Test-KesSecurityControl.ps1 -Probe Devices | Format-Table -AutoSize
```

2. Policy → *Security Controls → Device Control*: removable drives **Block** (as in Lab 04-01). *Trusted devices* → Add → by device ID: paste the `InstanceId` (or select the device from the KSC device list), users `CORP\GG-Finance-USB` (create the group on DC01 and add the test user), comment with the asset number.
3. Enable *Allow requests for temporary access* (KES Device Control, name differs by build). Practise the procedure: the user creates an access request file in the KES interface; the administrator grants temporary access for that device for 4 hours from KSC (device properties → *Grant access in offline mode*, or the Device Control access request handling of your version) and sends the access key back.
4. Test: the trusted stick works for a member of `GG-Finance-USB`; another stick is blocked; events *Device blocked* appear in KSC.

### Task 5 — Application Control allow-list

1. On CL01 (reference device, only approved software installed) create a category from the device: *Operations → Third-party applications → Application categories → Add → Category that includes executable files from selected devices* (name `Reference image CL01`), select CL01. Wait until the inventory of executable files is collected.
2. Policy → *Security Controls → Application Control*: mode **Allowlist** (default deny), rules: `Golden image` → category `Reference image CL01` → Everyone allowed; `Trusted updaters` (the predefined/system rule for Windows and Kaspersky components, keep it enabled). Action: **Test** first.
3. On CL01 run the unknown-program probe:

```powershell
.\Test-KesSecurityControl.ps1 -Probe AppCtl | Format-List
```

In test mode the program starts, and KSC receives an event that it *would have been blocked*. Review all such events for a day (here: an hour) — every legitimate program in them must be added to a category before enforcing.

4. Switch the action to **Apply rules (block)**, synchronize, run the probe again: `Result : Blocked`. Clean up: `.\Test-KesSecurityControl.ps1 -Probe AppCtl -CleanUp`.

## 9. Verification

| Command / view (where) | Proves |
|---|---|
| `Test-KesSecurityControl.ps1 -Probe Web` (CL01) | `intranet` 200/200; `social` blocked for both programs during work hours; `files` 200 in PowerShell, blocked in curl.exe |
| Events *Web page blocked* / Firewall *Network activity blocked* (KSC01) | Each block is attributed to the right component |
| `Test-KesSecurityControl.ps1 -Probe Devices` + USB test (CL01) | Trusted stick usable for `GG-Finance-USB`; other removable devices blocked |
| `Test-KesSecurityControl.ps1 -Probe AppCtl` (CL01) | Test mode: started + "would be blocked" event; enforcement: `Blocked` |
| Application category `Reference image CL01` | Contains executables collected from CL01 |
| `Get-NetTCPConnection -RemotePort 13000 -State Established` (CL01) | Management connection unaffected by the new Firewall rules |

## 10. Expected Output

Representative output; messages and codes vary by version and language.

```text
PS C:\Lab> .\Test-KesSecurityControl.ps1 -Probe Web | Format-Table -AutoSize
Probe Url                                               PowerShell                         CurlExe
----- ---                                               ----------                         -------
Web   http://intranet.corp.example.com:8088/            HTTP 200                           200
Web   http://social.corp.example.com:8088/              HTTP 200                           200
Web   http://files.corp.example.com:8088/download/tool.zip HTTP 200                        curl: (7) Failed to connect ... 000
```

The `social` line shows `HTTP 200` with KES's block page content or a blocked
connection depending on how Web Control injects its block page; check the page
body or the KSC event to tell the difference.

```text
PS C:\Lab> .\Test-KesSecurityControl.ps1 -Probe AppCtl | Format-List      # enforcement
Probe  : AppCtl
File   : C:\Users\Public\Downloads\KesAppCtlTest\LabUnknownTool.exe
Sha256 : 6B1F...(64 hex characters)
Result : Blocked: An error occurred trying to start process ... Access is denied.
```

## 11. Troubleshooting Scenarios

### Fault A — Intranet blocked after adding a broad rule

- **Break it:** Add a rule `Block all corp test sites` with address `http://*.corp.example.com:8088/*` and move it to position 1.
- **Symptoms:** Intranet also blocked; KSC event names the broad rule.
- **Diagnose:** Rule order in Web Control; the event's rule name.
- **Root cause:** Web Control rules are evaluated in order; the first matching rule decides.
- **Fix:** Put specific allow rules above broad block rules.

### Fault B — Firewall rule blocks the management connection

- **Break it:** Change the curl.exe rule to "any application", remote address `10.0.100.0/24`, all ports.
- **Symptoms:** CL01 stops synchronizing; you cannot undo the change from KSC because the agent cannot receive it.
- **Diagnose:** `Test-NetConnection KSC01 -Port 13000` fails from CL01; KES Firewall log lists blocked connections to 10.0.100.20.
- **Root cause:** Over-broad Firewall rule below/above the management rules (same failure as Lab 04-01 Fault A, now caused by an application rule).
- **Fix:** Locally: KES interface with the policy password to pause Firewall (or revert the checkpoint); then fix the rule in KSC. Always keep management rules first and test on one device.

### Fault C — Allow-list enforced too early

- **Break it:** Enforce Application Control before the category finished collecting from CL01.
- **Symptoms:** Users cannot start normal programs; many *Application startup blocked* events.
- **Diagnose:** Category content count; "would be blocked" events from test mode were not reviewed.
- **Root cause:** Default deny with an incomplete allow-list.
- **Fix:** Switch back to Test, wait for inventory, review events, add missing programs (by certificate where possible), then enforce on a pilot group first.

## 12. Final Solution

- Web Control: `Allow intranet` (1), `Block social in work hours` (2), block logging on; section locked.
- Firewall: management rules first, then `curl.exe` blocked to 10.0.100.10:8088; Network Threat Protection on and locked.
- Device Control: removable drives blocked, department stick trusted by instance ID for `GG-Finance-USB`, temporary access procedure documented.
- Application Control: allowlist mode with `Golden image` (category from CL01) and trusted updaters, enforced after a test period.
- R1 routes the segments ([R1.cfg](configs/final/R1.cfg)).

## 13. Lessons Learned

- Choose the control by what you want to restrict: a destination for everyone (Web Control) or a program's network access (Firewall application rule).
- Rule order matters in both Web Control and Firewall; keep management rules on top.
- Trusted devices by instance ID and a documented temporary-access process make a USB block acceptable to the business.
- Application Control allow-lists succeed only after a test period with reviewed events; enforce on a pilot group first.

## 14. Cleanup and Reset

1. Stop the test site on DC01 (Ctrl+C; the script removes its firewall rule) and delete the DNS records: `foreach ($n in 'intranet','social','files') { Remove-DnsServerResourceRecord -ZoneName corp.example.com -Name $n -RRType A -Force }`; remove `GG-Finance-USB`.
2. In the KES policy roll back to the revision before this lab (*Revision history*), or: disable Web Control rules, delete the curl.exe Firewall rule, remove the trusted device, switch Application Control to off or test mode.
3. Delete the category `Reference image CL01` if not needed.
4. On CL01: `.\Test-KesSecurityControl.ps1 -Probe AppCtl -CleanUp`; detach the USB stick; or revert CL01 to the pre-lab checkpoint.
