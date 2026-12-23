# Lab 14-12 — Endpoint Telemetry and Posture Driving Network Access: MAB, RADIUS VLAN Assignment and CoA Quarantine

**Scope:** Exam — ENCOR 350-401 v1.2

| Item | Value |
|---|---|
| Lab ID | `encor-lab-14-12-endpoint-telemetry-nac-quarantine` |
| Track / Module | CCNP ENCOR — [14 Network Security](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | CML, EVE-NG, GNS3 (physical Catalyst switch recommended for the CoA part) |
| Requirements | IOSvL2 15.2 (CML reference image; IOL-L2 on CML-Free), Ubuntu SRV-AAA with FreeRADIUS + radclient + nginx, Ubuntu PC1 (all free). 3 nodes — fits CML-Free. No ISE or Secure Endpoint licence needed |
| Exam mapping | ENCOR 350-401 v1.2 — 5.4.b Endpoint security |
| Validation status | Static review — switch config checked by `tools/lint_configs.py`; `nac_enforce.py` lint-checked and run in dry-run mode against the sample data only; nothing was run on an emulator |

## 1. Objective

- Explain how endpoint security (EDR telemetry, posture) and network access control work together: the endpoint agent detects, the network contains.
- Configure MAB with RADIUS-assigned VLANs, accounting and a RADIUS CoA server (dynamic author) on the access switch.
- Triage an EDR-style event export and posture reports into allow / monitor / remediate / quarantine decisions.
- Push a quarantine decision to the network with a RADIUS CoA and verify the endpoint moves to a restricted VLAN.
- Release the endpoint after remediation and reconstruct the timeline from RADIUS accounting and switch logs.

## 2. Scenario

The SOC receives an alert: the EDR agent on `pc1` saw an unknown script connect to a known command-and-control
domain. The agent cannot block network connections on this host, so the network team must isolate the machine
within minutes, while still letting it reach the remediation server. Another host, `pc7`, is simply out of date
(posture failure) and must go to remediation too; `pc9` had malware that the agent already quarantined and only
needs monitoring. You build the automation that turns those signals into network access decisions.

| Role in a commercial design | Example product (concept) | This lab |
|---|---|---|
| Endpoint detection, event feed | Secure Endpoint events / API | `sample-data/endpoint-events.json` |
| Posture assessment | ISE posture module | `posture_check.py` output (`sample-data/posture-pc7.json`) |
| Policy decision and RADIUS server | ISE policy sets + ANC | `nac_enforce.py` + FreeRADIUS `files` |
| Enforcement | Switch with 802.1X/MAB + CoA | SW1 MAB, VLAN assignment, `dynamic-author` |

## 3. Required Devices

| Device | Role | Suggested image | Qty |
|---|---|---|---|
| SW1 | Access switch, gateway, DHCP, NAC enforcement | IOSvL2 15.2 (CML reference); physical Catalyst for guaranteed CoA behaviour | 1 |
| PC1 | Endpoint under investigation | Ubuntu 22.04/24.04 (free), MAC set to 52:54:00:0a:01:0a | 1 |
| SRV-AAA | FreeRADIUS, radclient, remediation web page, DNS | Ubuntu 22.04/24.04 with `freeradius`, `freeradius-utils`, `nginx`, `python3` (free) | 1 |

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1 pc1<br/>MAC 52:54:00:0a:01:0a<br/>VLAN 10 or 50 via RADIUS"] -- "Gi0/0 MAB + CoA" --- SW1["SW1 (IOSvL2)<br/>Vlan10 10.0.10.1 USERS<br/>Vlan50 10.0.50.1 QUARANTINE (ACL)<br/>Vlan100 10.0.100.1"]
    SW1 -- "Gi0/1 VLAN 100" --- AAA["SRV-AAA 10.0.100.20<br/>FreeRADIUS 1812/1813<br/>CoA → SW1 UDP 1700<br/>remediation web"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Notes |
|---|---|---|---|
| SW1 | Vlan10 / Vlan50 / Vlan100 | 10.0.10.1/24, 10.0.50.1/24, 10.0.100.1/24 | DHCP pools for 10 and 50 |
| PC1 | eth0 | DHCP: 10.0.10.50+ (USERS) or 10.0.50.50+ (QUARANTINE) | — |
| SRV-AAA | eth0 | 10.0.100.20/24, gw 10.0.100.1 | RADIUS, CoA client, web, DNS |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Access |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | Full |
| 50 | QUARANTINE | 10.0.50.0/24 | 10.0.50.1 | DHCP, DNS and HTTP/HTTPS to 10.0.100.20 only (QUARANTINE-IN) |
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 | Servers |
| 666 | BLACKHOLE | — | — | Unused ports |

## 7. Configuration Files

| Item | File |
|---|---|
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| FreeRADIUS excerpts | [configs/final/SRV-AAA/freeradius-nac.conf](configs/final/SRV-AAA/freeradius-nac.conf) |
| Decision engine | [scripts/nac_enforce.py](scripts/nac_enforce.py) |
| Sample EDR export | [scripts/sample-data/endpoint-events.json](scripts/sample-data/endpoint-events.json) |
| Sample posture report | [scripts/sample-data/posture-pc7.json](scripts/sample-data/posture-pc7.json) |

The sample data is invented for this lab and represents the *kind* of fields an EDR export contains; it is not the
format of any specific product API.

## 8. Implementation Steps

**Task 1 — RADIUS server.** On SRV-AAA install `freeradius freeradius-utils nginx`, add the SW1 client, create an
empty `/etc/freeradius/3.0/mods-config/files/nac-quarantine`, add the `$INCLUDE` line and the corporate entry for
PC1 at the top of `authorize` (see [freeradius-nac.conf](configs/final/SRV-AAA/freeradius-nac.conf)), and start
`sudo freeradius -X` in a terminal. Put a simple page in `/var/www/html/index.html` ("Your device is in remediation").

**Task 2 — PC1 identity.** Set the MAC so the RADIUS entries match:
`sudo ip link set eth0 down && sudo ip link set eth0 address 52:54:00:0a:01:0a && sudo ip link set eth0 up`.

**Task 3 — Switch NAC configuration.** Apply SW1.cfg. Key parts:

```text
aaa authentication dot1x default group RAD-NAC
aaa authorization network default group RAD-NAC
aaa accounting dot1x default start-stop group RAD-NAC
aaa server radius dynamic-author
 client 10.0.100.20 server-key CHANGE_ME_LAB_ONLY
 auth-type any
radius-server attribute 31 mac format ietf upper-case
interface GigabitEthernet0/0
 authentication order mab
 authentication port-control auto
 authentication periodic
 authentication timer reauthenticate server
 mab
```

**Task 4 — Normal admission.** Bring PC1's interface up and request DHCP (`sudo dhclient -v eth0`).

- `show authentication sessions interface Gi0/0 details` → method mab, Authz Success, VLAN 10.
- In `freeradius -X`: Access-Request with `Calling-Station-Id = "52-54-00-0A-01-0A"`, Access-Accept with `Tunnel-Private-Group-Id = "10"`.
- PC1 gets 10.0.10.x and can reach everything.

**Task 5 — Triage the endpoint signals.** On SRV-AAA (dry run, nothing changes):

```bash
python3 nac_enforce.py --events sample-data/endpoint-events.json --posture sample-data/posture-pc7.json
```

Read the decision for each host and explain it in your own words: why pc1 is *quarantine* (malicious network event
not contained), pc7 *remediate* (posture), pc9 only *monitor* (the agent contained the file). Change one event and
predict the result before re-running.

**Task 6 — Contain pc1.**

```bash
read -rs NAC_COA_SECRET; export NAC_COA_SECRET
sudo -E python3 nac_enforce.py --events sample-data/endpoint-events.json --posture sample-data/posture-pc7.json \
     --quarantine-file /etc/freeradius/3.0/mods-config/files/nac-quarantine --apply
```

The script writes the include file; restart the debug server (Ctrl+C, `sudo freeradius -X`) so the new entries are
read **before** the CoA arrives — the script sends a CoA `subscriber:command=bounce-host-port` for each quarantined
MAC. (If you ran it before restarting, send the CoA again by re-running the script.)

Expected sequence: radclient prints `CoA-ACK`; SW1 flaps Gi0/0; a new MAB Access-Request matches the quarantine
entry; the switch assigns VLAN 50; PC1 renews DHCP into 10.0.50.0/24.

**Task 7 — Verify containment from PC1.**

| Test | Command | Expected |
|---|---|---|
| Address | `ip -4 addr show eth0` | 10.0.50.x |
| Remediation | `curl -s http://10.0.100.20/` | remediation page |
| Everything else | `ping -c2 10.0.10.1`, `curl -m5 http://10.0.10.1` | blocked by QUARANTINE-IN |

On SW1: `show authentication sessions interface Gi0/0 details` (VLAN 50), `show ip access-lists QUARANTINE-IN` (deny counter).

**Task 8 — Release after remediation.** After "cleaning" PC1 (delete the script, rerun `posture_check.py`), edit
the event feed to add a `remediated` note (or remove pc1's malicious event), run the script with `--apply` again: the
include file no longer lists pc1. Send the CoA for pc1 manually:

```bash
echo 'Calling-Station-Id = "52-54-00-0A-01-0A", Cisco-AVPair = "subscriber:command=bounce-host-port"' \
  | radclient -x -S <(printf '%s\n' "$NAC_COA_SECRET") 10.0.100.1:1700 coa
```

PC1 returns to VLAN 10.

**Task 9 — Timeline.** From `/var/log/freeradius/radacct/10.0.100.1/detail-*` and SW1's log, write the incident
timeline: first admission, CoA time, quarantine session start, release. Include Audit-Session-Id values.

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `show authentication sessions interface Gi0/0 details` | SW1 | Method, status, assigned VLAN, session ID |
| `show aaa servers` | SW1 | RADIUS reachable; accounting counters |
| `show aaa clients detailed` (or `debug aaa coa`) | SW1 | CoA requests received from 10.0.100.20 |
| `show ip access-lists QUARANTINE-IN` | SW1 | Quarantine restrictions hit |
| `freeradius -X` | SRV-AAA | Accept attributes before/after quarantine |
| `radclient -x ... coa` output | SRV-AAA | CoA-ACK vs CoA-NAK |
| `detail-*` accounting files | SRV-AAA | Start/Stop records for the timeline |

## 10. Expected Output

Representative output:

```text
SW1# show authentication sessions interface GigabitEthernet0/0 details
            Interface:  GigabitEthernet0/0
          MAC Address:  5254.000a.010a
           IP Address:  10.0.50.51
            User-Name:  5254000a010a
               Status:  Authorized
               Domain:  DATA
       Oper host mode:  single-host
     Oper control dir:  both
        Authorized By:  Authentication Server
          Vlan Policy:  50
      Session timeout:  N/A
         Idle timeout:  N/A
    Common Session ID:  0A00640100000017001C2B4A
      Acct Session ID:  0x00000012
               Handle:  0x6E000008
Runnable methods list:
       Method   State
       mab      Authc Success
```

```text
Sent CoA-Request Id 113 from 0.0.0.0:41722 to 10.0.100.1:1700 length 74
        Calling-Station-Id = "52-54-00-0A-01-0A"
        Cisco-AVPair = "subscriber:command=bounce-host-port"
Received CoA-ACK Id 113 from 10.0.100.1:1700 to 10.0.100.20:41722 length 20
```

## 11. Troubleshooting Scenarios

**Fault A — CoA-NAK or no answer**

- *Break it:* change the `server-key` under `aaa server radius dynamic-author` (or send the CoA to port 3799).
- *Symptoms:* radclient prints `No reply from server` (wrong key: the switch silently drops) or a timeout (wrong port).
- *Diagnose:* `debug aaa coa` / `debug radius` on SW1; IOS listens on UDP 1700 by default, RFC 5176 uses 3799 (`port 3799` under dynamic-author changes it).
- *Fix:* align key and port.

**Fault B — CoA accepted but the endpoint stays in VLAN 10**

- *Break it:* run the script with `--apply` but do not reload FreeRADIUS.
- *Symptoms:* CoA-ACK, port flaps, the new Access-Accept still carries VLAN 10.
- *Diagnose:* `freeradius -X` shows the corporate entry matched; the include file was not read yet.
- *Fix:* the policy store must be updated before the CoA; order of operations matters (ISE does this atomically with ANC).

**Fault C — Quarantined endpoint keeps its old address**

- *Break it:* use `subscriber:command=reauthenticate` instead of `bounce-host-port`.
- *Symptoms:* VLAN changes on SW1 but PC1 keeps 10.0.10.x until the lease expires; nothing works.
- *Root cause:* without a link flap the client does not renew DHCP.
- *Fix:* use bounce-host-port for VLAN changes (or a dACL instead of a VLAN change).

**Fault D — Entry never matches**

- *Break it:* remove `radius-server attribute 31 mac format ietf upper-case`.
- *Symptoms:* Access-Reject (or default behaviour) for PC1; `freeradius -X` shows `Calling-Station-Id = "5254.000a.010a"`.
- *Fix:* keep the MAC format consistent between switch and server.

## 12. Final Solution

SW1 authenticates the endpoint port with MAB against FreeRADIUS, applies the RADIUS-assigned VLAN, accounts sessions
and accepts CoA from 10.0.100.20. Quarantine VLAN 50 reaches only DHCP, DNS and the remediation web server.
`nac_enforce.py` turns EDR events and posture into decisions, maintains the FreeRADIUS quarantine include file and
sends CoA bounce-host-port to enforce them. Files: [SW1](configs/final/SW1.cfg) · [FreeRADIUS](configs/final/SRV-AAA/freeradius-nac.conf) · [nac_enforce.py](scripts/nac_enforce.py).

## 13. Lessons Learned

- Endpoint security and NAC are complementary: the agent sees behaviour, the network enforces containment even when the host is compromised.
- Not every detection needs isolation: a contained detection is a monitoring case; a live C2 connection is not.
- CoA is the bridge from a security decision to the switch port; update the policy *before* sending it.
- A quarantine network must still allow remediation, otherwise the device can never become compliant.

> **ملاحظة:** رسالة CoA تجعل المنفذ يعيد المصادقة فوراً، لذلك يجب تحديث سياسة خادم RADIUS قبل إرسالها حتى يحصل الجهاز على شبكة الحجر.

## 14. Cleanup and Reset

1. SRV-AAA: empty `nac-quarantine`, remove the `$INCLUDE` and PC1 entries and the SW1 client, restart FreeRADIUS; `unset NAC_COA_SECRET`; remove the remediation page (or revert the VM snapshot).
2. PC1: restore the original MAC address.
3. SW1: `write erase` + `reload` without saving. GNS3: delete or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-12-endpoint-telemetry-nac-quarantine --replace`. CML: Stop → Wipe → Delete.
