# Lab 03-03-03 — RADIUS and 802.1X Fault Hunt: Secrets, Source Address, Policy Conditions, Certificates and VLAN Attributes

| Item | Value |
|---|---|
| Lab ID | `win-lab-03-03-03-radius-8021x-fault-hunt` |
| Track / Module | Windows Server — [03-03 NPS, RADIUS and Remote Access](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — redundant NPS design plus a six-fault troubleshooting exercise |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | GNS3, EVE-NG, CML (fits CML-Free: 5 nodes), Hyper-V/VMware for the Windows VMs, or a physical Catalyst |
| Requirements | Windows Server 2022/2025 evaluation (180-day, free) x3; Windows 11 Enterprise evaluation (90-day, free); Cisco IOSvL2 15.2 (CML licence or own image) or Catalyst 9000v/physical Catalyst — details in section 3 |
| Exam mapping | Modern: AZ-802 "Troubleshoot connectivity issues" (network access) — NPS itself is not an AZ-802 topic; Legacy: MCSA 70-741 "Implement NPS" |
| Scope | Supplementary — Windows Server 2022/2025 NPS, Cisco IOS 15.2 AAA |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Add a secondary NPS server by exporting/importing the configuration and configure the switch for RADIUS failover with dead-server detection.
- Read RADIUS evidence on both ends: NPS events 6272/6273 (reason codes), NPS system events 13 and 18, IAS/NPS accounting logs, `show aaa servers`, `test aaa`, `debug radius`.
- Diagnose six independent faults that each break a different part of the chain: switch source address, backup server address, shared secret, client friendly-name condition, supplicant trust of the server certificate, and the VLAN attribute.
- Practise a layered method: **reachability → RADIUS client identity → secret → policy match → EAP/certificate → authorisation attributes**.

## 2. Scenario

After the rollout of lab [03-03](../win-lab-03-03-nps-8021x-radius/README.md), Corp Example added a second NPS (SRV-NPS02) for resilience,
re-addressed the switch management and "standardised" names. Since the change window:

1. No user on SW1 can authenticate; ports fall back to the guest VLAN.
2. During a planned reboot of SRV-NPS01 authentication stops completely, although SRV-NPS02 is up.
3. Network admins can no longer SSH to SW1 with their AD accounts (local fallback still works).
4. After the client image was rebuilt, CL01 never finishes 802.1X even when the switch side is fixed.
5. Once CL01 finally authenticates, it ends up with no network at all instead of VLAN 10.

Your job: restore service, then prove failover works by stopping NPS on SRV-NPS01 while CL01 re-authenticates.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS, Enterprise Root CA `CORP-ROOT-CA` | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| SRV-NPS01 | Primary NPS (from lab 03-03) | Windows Server 2022/2025 | 2 / 2 GB | 1 |
| SRV-NPS02 | Secondary NPS | Windows Server 2022/2025 | 2 / 2 GB | 1 |
| SW1 | Multilayer switch, authenticator | Cisco IOSvL2 15.2 (or Catalyst 9000v / physical) | 1 / 768 MB | 1 |
| CL01 | Supplicant | Windows 11 Pro/Enterprise | 2 / 4 GB | 1 |

**IOSvL2 caveat:** IOSvL2 accepts the 802.1X/AAA CLI and sends real RADIUS requests (`test aaa`, device administration), but its
data-plane enforcement of 802.1X on access ports is incomplete. Faults 1–3 are fully reproducible on IOSvL2; for faults 4–5 use
Catalyst 9000v or a physical Catalyst, or observe them on the NPS side only.

**Requirements (lab.yaml `requirements`):**

- Windows Server 2022 or 2025 evaluation (180-day, free from the Microsoft Evaluation Center) or licensed media, 3 VMs (DC01 runs AD CS)
- Windows 11 Enterprise evaluation (90-day, free) or Windows 11 Pro/Enterprise licence
- Cisco IOSvL2 15.2 (CML reference platform image or own image; CML-Free substitutes IOL-L2) for RADIUS/AAA tests; Catalyst 9000v or a physical Catalyst for reliable 802.1X port enforcement
- Emulator or hypervisor: GNS3 2.2 (free), EVE-NG Community (free), CML 2.x, Hyper-V or VMware Workstation

## 4. Topology

```mermaid
flowchart TB
    SW1["SW1 (IOSvL2)<br/>Vlan100 10.0.100.1 (RADIUS source)<br/>Vlan10 10.0.10.1 / Vlan30 10.0.30.1<br/>Loopback0 10.0.0.11"]
    DC01["DC01<br/>10.0.100.10<br/>DNS, CORP-ROOT-CA"]
    N1["SRV-NPS01<br/>10.0.100.30<br/>primary"]
    N2["SRV-NPS02<br/>10.0.100.32<br/>secondary"]
    CL01["CL01<br/>802.1X PEAP<br/>→ VLAN 10 / guest 30"]
    SW1 -- "Gi0/1 VLAN 100" --- DC01
    SW1 -- "Gi0/2 VLAN 100" --- N1
    SW1 -- "Gi0/3 VLAN 100" --- N2
    SW1 -- "Gi1/0 802.1X" --- CL01
    SW1 -. "RADIUS 1812/1813 (group RADIUS-NPS: NPS01, then NPS02)" .-> N1
    SW1 -. "failover after dead-criteria" .-> N2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| SW1 | Vlan100 | 10.0.100.1/24 | — | Server gateway; **the** RADIUS source address registered on both NPS |
| SW1 | Vlan10 | 10.0.10.1/24 | — | STAFF, IOS DHCP pool |
| SW1 | Vlan30 | 10.0.30.1/24 | — | GUEST, IOS DHCP pool |
| SW1 | Loopback0 | 10.0.0.11/32 | — | Management loopback (not a RADIUS client) |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | DC/DNS/CA |
| SRV-NPS01 | Ethernet | 10.0.100.30/24 | 10.0.100.1 | Primary NPS |
| SRV-NPS02 | Ethernet | 10.0.100.32/24 | 10.0.100.1 | Secondary NPS |
| CL01 | Ethernet | DHCP 10.0.10.50–.254 | 10.0.10.1 | Staff after authentication |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports | Assignment |
|---|---|---|---|---|---|
| 10 | STAFF | 10.0.10.0/24 | 10.0.10.1 | Gi1/0 (dynamic) | RADIUS Tunnel-Pvt-Group-ID **10** |
| 30 | GUEST | 10.0.30.0/24 | 10.0.30.1 | Gi1/0 (no-response fallback) | `authentication event no-response action authorize vlan 30` |
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 | Gi0/1–Gi0/3 | Static |
| 666 | BLACKHOLE | — | — | Gi0/0 | Shut down |
| 999 | AUTH-DEFAULT | — | — | Gi1/0 static | Unused VLAN before authentication |

## 7. Configuration Files

| File | Device | Purpose |
|---|---|---|
| [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | SW1 | Start state **with faults** (do not diff it against the final config before the hunt) |
| [configs/final/SW1.cfg](configs/final/SW1.cfg) | SW1 | Working configuration |
| [scripts/Copy-NpsLabConfiguration.ps1](scripts/Copy-NpsLabConfiguration.ps1) | SRV-NPS02 | Install NPAS, register in AD, import NPS01's exported configuration, enable auditing |
| [scripts/Invoke-RadiusLabFault.ps1](scripts/Invoke-RadiusLabFault.ps1) | SRV-NPS01 / SRV-NPS02 | Injects the NPS-side faults (answer key) |
| [scripts/Get-RadiusLabEvidence.ps1](scripts/Get-RadiusLabEvidence.ps1) | Either NPS | Read-only: 6272/6273 with reason codes, events 13/18, RADIUS clients, certificates, firewall rules |

## 8. Implementation Steps

**Task 1 — Build the secondary NPS.** On SRV-NPS01: `Export-NpsConfiguration -Path \\srv-nps02\c$\NPS\nps01.xml`. On SRV-NPS02:

```powershell
.\Copy-NpsLabConfiguration.ps1 -ImportPath C:\NPS\nps01.xml -WhatIf
.\Copy-NpsLabConfiguration.ps1 -ImportPath C:\NPS\nps01.xml
```

The import copies RADIUS clients (including their shared secrets), policies and settings. Enrol SRV-NPS02 for its own
*RAS and IAS Server* certificate and **re-select it** in the PEAP settings of every network policy on SRV-NPS02 — the import
references NPS01's certificate, which does not exist on NPS02. Take checkpoints `pre-lab-03-03-03` on all Windows VMs.

**Task 2 — Load the faulty switch and inject the NPS faults.**

```text
SW1: paste configs/initial/SW1.cfg, replace every CHANGE_ME_LAB_ONLY on the device with the real lab secrets
```

```powershell
# SRV-NPS01, then SRV-NPS02 (answer key - an instructor or lab partner should run it)
.\Invoke-RadiusLabFault.ps1 -Fault All
```

Two faults are manual (an instructor applies them without telling you):

- In policy `Wired-8021X-Staff` on both NPS servers set *Tunnel-Pvt-Group-ID* to `20`.
- On CL01, in the wired profile's PEAP properties, untick `CORP-ROOT-CA` under *Trusted Root Certification Authorities* and keep *Verify the server's identity* ticked.

**Task 3 — Hunt layer by layer.** Do not change anything until you can name the layer:

| Layer | Switch evidence | NPS evidence |
|---|---|---|
| Reachability | `ping 10.0.100.30 source Vlan100`; `show aaa servers` (state, timeouts) | `Test-NetConnection` is useless for UDP — check `Get-NetFirewallRule -DisplayGroup 'Network Policy Server'` |
| RADIUS client identity | `show running-config \| include source-interface` | System log, source *NPS*: **event 13** — request from an unknown client address |
| Shared secret | `show aaa servers` (rejects without NPS events) | **event 18** — invalid Message-Authenticator / secret mismatch |
| Policy match | `test aaa group RADIUS-NPS <user> <password> legacy` | Security log **6273**, *Reason Code* 48 (no network policy matched), *Network Policy Name* |
| EAP / certificate | `show authentication sessions interface Gi1/0 details` | 6273 without a completed PEAP exchange; client evidence: *Microsoft-Windows-Wired-AutoConfig/Operational* |
| Authorisation attributes | `debug radius authentication` (look at Tunnel-Private-Group-Id), `show authentication sessions … details` (Authz failed) | 6272 shows *granted* — NPS did its job |

```powershell
.\Get-RadiusLabEvidence.ps1 -Minutes 30        # on each NPS server
```

**Task 4 — Prove failover.** With everything fixed: `Stop-Service IAS` on SRV-NPS01, then `clear authentication sessions interface Gi1/0` on SW1.
`show aaa servers` marks NPS01 *DEAD* after the dead-criteria (5 s, 3 tries) and CL01 authenticates against NPS02 (event 6272 on SRV-NPS02).
`Start-Service IAS` afterwards; NPS01 returns to *UP* after the 15-minute deadtime.

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| RADIUS source | `show running-config \| section aaa group` | `ip radius source-interface Vlan100` |
| Both servers healthy | `show aaa servers` | NPS01 and NPS02 *UP*, address 10.0.100.30/10.0.100.32 |
| Authentication test | `test aaa group RADIUS-NPS <staff-user> <password> legacy` | *User successfully authenticated* |
| Session | `show authentication sessions interface Gi1/0 details` | Status Authorized, Vlan Group 10, method dot1x |
| Policy used | Event 6272 on the answering NPS | *Network Policy Name* = `Wired-8021X-Staff` |
| Admin login | `ssh -l <admin> 10.0.100.1` | Privilege 15 via `SW-Admin-Login` policy |
| Failover | Task 4 | 6272 on SRV-NPS02 while NPS01 is stopped |
| Client | `netsh lan show interfaces` on CL01 | *Authentication succeeded*; `ipconfig` shows 10.0.10.x |

## 10. Expected Output

Representative output; counters and timestamps will differ.

```text
SW1# show aaa servers          ! initial state, before fixing

RADIUS: id 1, priority 1, host 10.0.100.30, auth-port 1812, acct-port 1813
     State: current UP, duration 812s, previous duration 0s
     Dead: total time 0s, count 0
     Authen: request 6, timeouts 6, failover 0, retransmission 4
             Response: accept 0, reject 0, challenge 0
RADIUS: id 2, priority 2, host 10.0.100.23, auth-port 1812, acct-port 1813
     State: current DEAD, duration 120s, previous duration 0s
```

```text
Event 13, NPS (System log, SRV-NPS01)
A RADIUS message was received from the invalid RADIUS client IP address 10.0.0.11.
```

```text
PS C:\> .\Get-RadiusLabEvidence.ps1 -Minutes 30       # SRV-NPS01 after fixing faults 1-3

TimeCreated          Id   Result  User            Client  Policy              ReasonCode
-----------          --   ------  ----            ------  ------              ----------
12/10/2026 10:41:07  6273 Denied  CORP\netadmin1  SW-01   -                   48
12/10/2026 10:44:52  6272 Granted CORP\user1      SW-01   Wired-8021X-Staff   0
```

```text
SW1# show authentication sessions interface GigabitEthernet1/0 details   ! after all fixes
            Interface:  GigabitEthernet1/0
          MAC Address:  0050.5600.0a50
           IP Address:  10.0.10.51
            User-Name:  CORP\user1
               Status:  Authorized
               Domain:  DATA
           Vlan Group:  Vlan: 10
  Method status list:
       Method           State
       dot1x            Authc Success
```

## 11. Troubleshooting Scenarios

**Fault 1 — RADIUS packets sourced from an unregistered address (ticket 1)**

- *Injected:* `configs/initial/SW1.cfg` uses `ip radius source-interface Loopback0` (10.0.0.11).
- *Symptoms:* every request times out from the switch's point of view; ports fall back to the guest VLAN; `test aaa` reports *timeout*.
- *Diagnose:* NPS System log **event 13** names 10.0.0.11; `Get-NpsRadiusClient` lists only 10.0.100.1. NPS silently drops packets from unknown clients — it does not send Access-Reject.
- *Fix:* `aaa group server radius RADIUS-NPS` / `ip radius source-interface Vlan100` (or register the new address on **both** NPS servers if the change was intended).

**Fault 2 — Backup server configured with the wrong address (ticket 2)**

- *Injected:* `radius server NPS02` points at 10.0.100.23.
- *Symptoms:* invisible while NPS01 answers; during NPS01 maintenance all authentication fails.
- *Diagnose:* `show aaa servers` — server id 2 is *DEAD* with timeouts and has never received a response; compare with `Get-NetIPAddress` on SRV-NPS02.
- *Fix:* `radius server NPS02` / `address ipv4 10.0.100.32 auth-port 1812 acct-port 1813`. Lesson: test failover after every change, not only the primary path.

**Fault 3 — Shared secret mismatch on the secondary only (ticket 2, second layer)**

- *Injected:* `Invoke-RadiusLabFault.ps1 -Fault SecretMismatch` on SRV-NPS02 replaces SW1's secret with a random value.
- *Symptoms:* after fixing fault 2, failover still fails; requests reach NPS02 but are never answered usefully.
- *Diagnose:* SRV-NPS02 System log **event 18** (Message-Authenticator not valid — the shared secret differs); no 6272/6273 because the packet is discarded before policy evaluation.
- *Fix:* `Set-NpsRadiusClient -Name SW1 -SharedSecret` with the correct secret (prompted securely), or re-import the configuration from NPS01. Keep one secret per NAS and store it in a vault.

**Fault 4 — Renamed RADIUS client breaks a policy condition (ticket 3)**

- *Injected:* `Invoke-RadiusLabFault.ps1 -Fault ClientRename` on SRV-NPS01 recreates the RADIUS client as `SW-01`.
- *Symptoms:* 802.1X keeps working, but admin SSH logins with AD accounts fail and the switch falls back to the local account.
- *Diagnose:* 6273 for the admin with *Reason Code 48* and *Client Friendly Name* `SW-01`; policy `SW-Admin-Login` requires *Client Friendly Name = SW1*.
- *Root cause:* a policy condition depends on an NPS-local label, not on anything the switch sends. Renaming the label silently changes policy matching.
- *Fix:* rename the client back (or change the condition to *Client IPv4 Address* / *NAS Identifier*, which the switch actually sends).

**Fault 5 — Supplicant does not trust the NPS certificate (ticket 4)**

- *Injected:* manually, on CL01: `CORP-ROOT-CA` unticked in the PEAP trusted roots, server validation still required.
- *Symptoms:* CL01 starts EAP, then the session times out or fails; switch shows `dot1x Authc Failed`; users see *"Can't connect to this network"* or are silently moved to the guest VLAN.
- *Diagnose:* NPS shows no successful 6272 and, depending on how far the TLS handshake got, a 6273 for the computer/user or nothing conclusive — the decisive evidence is on the client:
  *Applications and Services Logs → Microsoft → Windows → Wired-AutoConfig → Operational* (failure reason refers to server certificate validation), and `netsh lan show profiles`.
- *Fix:* trust `CORP-ROOT-CA` and keep `srv-nps01.corp.example.com;srv-nps02.corp.example.com` in *Connect to these servers* — note that NPS02 presents its **own** certificate, so both names must be allowed.

**Fault 6 — Wrong VLAN attribute (ticket 5)**

- *Injected:* manually, Tunnel-Pvt-Group-ID `20` in `Wired-8021X-Staff`.
- *Symptoms:* NPS logs **6272 granted**, yet the port does not come up in a usable VLAN.
- *Diagnose:* `debug radius authentication` shows `Tunnel-Private-Group-Id [81] … "20"`; `show vlan brief` has no VLAN 20; the session shows an authorisation failure.
- *Root cause:* authentication succeeded but the authorisation result refers to a VLAN that does not exist on the switch, so the switch rejects the session.
- *Fix:* set the attribute back to `10` (VLAN ID, or the VLAN name `STAFF`) on **both** NPS servers, then `clear authentication sessions interface Gi1/0`.

## 12. Final Solution

- **SW1:** [configs/final/SW1.cfg](configs/final/SW1.cfg) — source `Vlan100`, NPS01 10.0.100.30 and NPS02 10.0.100.32 in group `RADIUS-NPS`, dead-criteria 5 s/3 tries, deadtime 15 min.
- **SRV-NPS01/02:** identical RADIUS client `SW1` (10.0.100.1, same secret), policies `SW-Admin-Login`, `Wired-8021X-Staff` (VLAN 10), `Deny-All-Wired`; each server uses its own PEAP certificate.
  [Copy-NpsLabConfiguration.ps1](scripts/Copy-NpsLabConfiguration.ps1) keeps them in sync; [Get-RadiusLabEvidence.ps1](scripts/Get-RadiusLabEvidence.ps1) shows only 6272 events.
- **CL01:** wired profile trusts `CORP-ROOT-CA` and allows both NPS server names.

## 13. Lessons Learned

- NPS drops unknown clients (event 13) and bad secrets (event 18) **before** policy evaluation — no 6273 means look at the System log and the switch.
- A RADIUS client is identified by source IP; any change of `ip radius source-interface`, VRF or routing must be mirrored on every NPS.
- Redundancy is only real if you test failover: wrong backup addresses and per-server secret drift stay hidden until the primary fails.
- Policy conditions based on NPS-local labels (friendly names) are fragile; prefer attributes the NAS sends.
- 6272 means NPS granted access — if the user still has no network, the problem is in the authorisation attributes or on the switch.
- With multiple NPS servers, every server needs its own certificate and the supplicant must accept all of their names.

References: Microsoft Learn — [NPS event logging and reason codes](https://learn.microsoft.com/troubleshoot/windows-server/networking/troubleshoot-network-policy-server),
[Export and import NPS configuration](https://learn.microsoft.com/windows-server/networking/technologies/nps/nps-manage-export);
Cisco — IOS 15.2 *Securing User Services Configuration Guide: IEEE 802.1X Port-Based Authentication* and *RADIUS Server Load Balancing / dead-server detection*.

## 14. Cleanup and Reset

1. **Windows VMs:** revert `pre-lab-03-03-03` on SRV-NPS01, SRV-NPS02 and CL01. Without checkpoints: rename the RADIUS client back to `SW1`, set the correct secret
   on SRV-NPS02, restore Tunnel-Pvt-Group-ID 10, re-trust `CORP-ROOT-CA` on CL01; make sure IAS runs on SRV-NPS01 (`Start-Service IAS`).
2. **SRV-NPS02 (if not kept):** `netsh ras delete registeredserver domain=corp.example.com server=SRV-NPS02`, `Uninstall-WindowsFeature NPAS`, delete `C:\NPS\nps01.xml`
   (it contains RADIUS shared secrets — treat the export as a secret).
3. **SW1:** turn off debugging (`undebug all`), then `write erase` and `reload`, or push the initial config again with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs --configs initial`.
4. **Emulator project:** delete in `python3 tools/gns3_launcher.py`; CML/EVE-NG: stop, wipe and delete the lab.
