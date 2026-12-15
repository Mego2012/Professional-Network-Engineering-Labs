# Lab 14-04 — Security Program Baseline: User Awareness, Training Gates and Physical Access Control

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-14-04-security-program-physical-access` |
| Track / Module | CCNA — [14 Network Security Fundamentals](../../README.md) |
| Level | 1 Fundamentals — build and evidence the three security program elements for one small site |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML, Packet Tracer (with the limits in section 3) |
| Requirements | IOSv 15.9 + IOSvL2 15.2 (CML reference images; CML-Free uses IOL-XE/IOL-L2), VPCS or Alpine Linux hosts (free), a spreadsheet or text editor for the deliverables; 5 nodes, fits CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 5.2 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Turn the three CCNA **security program elements** — **user awareness**, **training** and **physical access
  control** — into concrete controls, each with an owner, a metric, evidence and an acceptance criterion.
- Measure an awareness campaign: calculate click, credential-submission and report rates from a phishing
  simulation and decide whether the program target is met.
- Configure the device-side supports of the program: legal/awareness banners, privilege levels that follow the
  training a person has completed, console and AUX timeouts, disabled and parked unused ports, a one-device lobby
  port, and configuration-change logging.
- Prove each control with a test (a visitor plugs in, an untrained user tries to change the configuration) and
  correlate switch logs with a door badge log to reconstruct a physical-access event.

## 2. Scenario

A 25-person design office passed a penetration test only partly. The report lists three program-level findings,
not technical bugs:

| # | Finding | Program element |
|---|---|---|
| F1 | 18 of 120 staff clicked a simulated phishing link; only 30 reported it | User awareness |
| F2 | A summer intern with no network training had the same `privilege 15` account as the network administrator | Training |
| F3 | The tester walked into the lobby, plugged a laptop into a wall jack and reached the office VLAN; the wiring closet door was propped open and the switch console was logged in | Physical access control |

Management wants a **security program baseline** that an auditor can check: what each control is, who owns it, how
it is measured and what evidence proves it works. You own the network part: R1 and SW1 must support the program
and produce the evidence.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer | Qty |
|---|---|---|---|---|
| R1 | Router-on-a-stick, DHCP, banners, privilege levels, change logging | Cisco IOSv 15.9 (CML-Free: IOL-XE) | ISR4331 / 2911 | 1 |
| SW1 | Access switch: office, admin, lobby and unused ports | Cisco IOSvL2 15.2 (CML-Free: IOL-L2) | 2960-24TT | 1 |
| PC1 | Office user, DHCP in VLAN 10 | VPCS or Alpine Linux | PC-PT | 1 |
| PC-ADMIN | Administrator in the wiring closet, VLAN 99 | Alpine Linux with `openssh-client` | PC-PT | 1 |
| VISITOR | Unknown laptop plugged in by a visitor | VPCS or Alpine Linux | Laptop-PT | 1 |

> **Requirements and licensing:** IOSv/IOSvL2 are Cisco CML reference platform images (CML Personal/Enterprise;
> GNS3 and EVE-NG need a legally obtained copy); CML-Free substitutes IOL-XE/IOL-L2 and the 5 nodes fit its limit.
> VPCS and Alpine Linux are free. The deliverables (program matrix, metrics, incident table) need only a spreadsheet
> or text editor. **Packet Tracer:** banners, privilege levels, port security and `shutdown` work; `archive log
> config` and `aaa authorization console` may not be accepted — do those steps on IOSv/IOL. Packet Tracer 2960
> ports are `FastEthernet0/1`… — map Gi0/1–Gi0/3 to Fa0/1–Fa0/3 and Gi1/0–1/3 to Fa0/10–Fa0/13.
> **AUX line:** physical ISR routers have an AUX port; some virtual images do not list `line aux 0`. If the command is
> rejected, record "no AUX port on this platform" in the deliverable instead.

## 4. Topology

```mermaid
flowchart TB
    R1["R1<br/>Gi0/0.10 10.0.10.1/24<br/>Gi0/0.99 10.0.99.1/24"] == "Gi0/0 — trunk 10,99 native 999 — Gi0/0" === SW1["SW1<br/>Vlan99 10.0.99.2/24<br/>wiring closet"]
    SW1 -- "Gi0/1 VLAN 10 (desk A-01)" --- PC1["PC1<br/>DHCP 10.0.10.x"]
    SW1 -- "Gi0/2 VLAN 99 (closet jack)" --- ADM["PC-ADMIN<br/>10.0.99.10/24"]
    SW1 -- "Gi0/3 VLAN 10 (lobby jack)<br/>port security max 1" --- VIS["VISITOR<br/>DHCP 10.0.10.x"]
    SW1 -. "Gi1/0–Gi1/3 VLAN 666 shutdown" .- UNUSED["Unused wall jacks"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| R1 | Gi0/0.10 | 10.0.10.1/24 | — | USERS gateway, DHCP pool USERS (.10–.254) |
| R1 | Gi0/0.99 | 10.0.99.1/24 | — | MGMT gateway |
| R1 | Gi0/1 | — | — | Unused, shut |
| SW1 | Vlan99 | 10.0.99.2/24 | 10.0.99.1 | Switch management |
| PC1 | eth0 | DHCP 10.0.10.x/24 | 10.0.10.1 | Office user |
| PC-ADMIN | eth0 | 10.0.99.10/24 | 10.0.99.1 | Administrator |
| VISITOR | eth0 | DHCP 10.0.10.x/24 (until blocked) | 10.0.10.1 | Test device |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | Gi0/1 (desk), Gi0/3 (lobby, max 1 MAC) |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | Gi0/2, SVI |
| 666 | BLACKHOLE | — | — | Gi1/0–Gi1/3 (shutdown) |
| 999 | NATIVE-UNUSED | — | — | Native VLAN on the trunk |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 final configuration |
| [configs/final/SW1.cfg](configs/final/SW1.cfg) | SW1 final configuration |

The program matrix, awareness metrics and incident table are deliverables you write in Tasks 2, 5 and 6.
Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Baseline connectivity.** Apply VLANs, the trunk, the subinterfaces, the DHCP pool, the SVI and the
`netadmin` account from the final configs, **without** the banners, privilege levels, `archive` and port-security
lines yet. Generate the SSH key on both devices (`crypto key generate rsa modulus 2048 label SSH-KEY`). Check that
PC1 and VISITOR get DHCP addresses and that PC-ADMIN can `ssh netadmin@10.0.99.2`. Note that VISITOR on the lobby
jack is a full member of the office VLAN — this is finding F3 reproduced.

**Task 2 — Write the program matrix (deliverable D1).** Create a table with one row per control. Minimum content:

| Element | Control | Owner | Metric | Evidence | Acceptance criterion |
|---|---|---|---|---|---|
| User awareness | Quarterly phishing simulation + 15-minute debrief | HR + IT security | Click rate, report rate | Campaign report | Click rate ≤ 10 %, report rate ≥ 40 % |
| User awareness | Login/exec banners state monitoring and the reporting contact | Network team | Banner present on 100 % of devices | `show banner` output | Every device shows the same three banners |
| Training | Network access level follows completed training (none → level 1, help-desk course → level 5, CCNA-level course → level 15) | Network lead | Accounts whose level exceeds their training | Account list vs training records | 0 mismatches |
| Physical access | Wiring closet locked, badge-controlled, console sessions time out | Facilities + network team | Open-door alarms, console idle time | Badge log, `show run \| section line con` | Console `exec-timeout` ≤ 5 min |
| Physical access | Unused jacks disabled; lobby jack limited to one device | Network team | Unused ports up | `show interfaces status` | 0 unused ports in `connected` state |
| Physical access | Every configuration change is logged with user name | Network team | Changes without a ticket | `show archive log config all` | Every change maps to a ticket |

Add at least two rows of your own (for example clean-desk checks or visitor escorting). Each row must be
**measurable** — "staff are aware" is not a criterion, "report rate ≥ 40 %" is.

**Task 3 — Awareness support on the devices.** Apply the three banners to R1 and SW1:

```text
banner login ^
NOTICE: Authorised users only. Use of this device is logged and reviewed.
Unauthorised access is a disciplinary and legal matter.
^
banner motd ^
Change window: Tuesdays 18:00-20:00. Emergency changes need a ticket number.
^
banner exec ^
Report suspicious e-mail, calls or visitors to security@lab.example.com (ext. 4000).
^
```

Where each banner appears: **MOTD** and **login** are shown before authentication (SSH clients show them as the
pre-login banner, so keep them free of internal detail); **exec** is shown only after a successful login, so the
reporting contact reaches only authenticated staff. Test from PC-ADMIN with `ssh netadmin@10.0.99.1` and write down
the order in which the banners appear.

**Task 4 — Calculate the awareness metrics (deliverable D2).** The phishing simulation exported these numbers:

| Group | Sent | Opened | Clicked link | Submitted credentials | Reported to security |
|---|---|---|---|---|---|
| Design | 70 | 52 | 12 | 5 | 14 |
| Admin & finance | 30 | 27 | 5 | 1 | 9 |
| Management | 20 | 15 | 1 | 0 | 7 |
| **Total** | **120** | **94** | **18** | **6** | **30** |

1. Calculate per group and in total: click rate = clicked ÷ sent, submission rate = submitted ÷ sent, report rate =
   reported ÷ sent. Round to one decimal place.
2. Compare the totals with the acceptance criteria in D1 (click ≤ 10 %, report ≥ 40 %).
3. Name the group that most needs targeted training and justify it with two numbers.
4. Propose the next campaign target. Check your arithmetic against the answers in section 10.

**Task 5 — Training gates as privilege levels.** Create one account per training stage and let the privilege level
follow the training record:

```text
username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
username helpdesk privilege 5 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
username trainee privilege 1 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
privilege exec level 5 clear counters
privilege exec level 5 show logging
aaa new-model
aaa authentication login default local
aaa authorization exec default local
aaa authorization console
```

- `privilege exec level 5 <command>` moves a command to level 5, so a help-desk user who passed the course can clear
  counters and read the log while troubleshooting, but cannot enter configuration mode.
- `aaa authorization exec default local` applies the user's level at login over SSH; `aaa authorization console`
  extends that to the console, otherwise console users always start at level 1 and type `enable`.
- Replace `CHANGE_ME_LAB_ONLY` with different lab passwords of at least 12 characters before you apply the lines
  (`security passwords min-length 12` rejects shorter ones).

Log in as each user and run `show privilege`, `clear counters`, `show logging` and `configure terminal`. Record which
commands each level may run (deliverable D1, training row evidence).

**Task 6 — Physical access controls on SW1 and R1.**

1. Console and AUX: `line con 0` → `exec-timeout 3 0`; on R1 `line aux 0` → `no exec`, `transport input none`,
   `transport output none`, `exec-timeout 0 1`. A session left open in a closet now closes after 3 minutes, and the
   AUX port (often wired to a modem in old installations) cannot start an exec.
2. Unused jacks: `interface range GigabitEthernet1/0 - 3`, `switchport access vlan 666`, `shutdown`, with a
   description that says how to request activation. Parking in VLAN 666 means that a port enabled by mistake still
   lands in a VLAN with no gateway.
3. Lobby jack Gi0/3: `switchport port-security maximum 1`, `violation shutdown`, `mac-address sticky`. The kiosk PC
   learned first is the only device allowed; anything else err-disables the port and raises a log message.
4. Change accountability: the `archive` → `log config` block with `notify syslog contenttype plaintext` and
   `hidekeys` writes every configuration command with the user name to the log, without secrets.

**Task 7 — Prove the physical controls (deliverable D3).**

1. Note the time with `show clock` on SW1. Connect VISITOR to Gi1/0 (an unused jack) — the link stays down.
2. Connect the kiosk (PC1 role, or a second VPCS) to Gi0/3, let it get an address so its MAC is learned, then swap the
   cable to VISITOR. The port goes err-disabled.
3. On SW1 collect `show logging | include PSECURE|LINK|SYS-5-CONFIG|PARSER`, `show port-security interface
   GigabitEthernet0/3`, `show interfaces status err-disabled`.
4. Correlate with this badge log from the facilities system and fill an incident table (time, door/port, person or
   MAC, action, control that worked):

   ```text
   2026-12-15 09:41:07  LOBBY-ENTRY      badge V-117 (visitor, escort: none)  GRANTED
   2026-12-15 09:44:52  CLOSET-2F        door forced/propped open              ALARM
   2026-12-15 09:46:10  CLOSET-2F        badge E-031 (IT)                      GRANTED
   ```

   Replace the times with the ones you recorded so the switch events fall between them. The deliverable answers:
   which control stopped the visitor, which control failed (no escort), and what evidence an auditor would ask for.
5. Recover the lobby port the supported way: remove the visitor, then `shutdown` / `no shutdown` on Gi0/3 (or wait
   for `errdisable recovery interval 600`).

**Task 8 — Program review against the criteria.** Mark every D1 row *met* or *not met* using the evidence from
Tasks 3–7. A row without evidence is *not met*.

## 9. Verification

| # | Command / check | Expected | Proves |
|---|---|---|---|
| 1 | PC-ADMIN `ssh netadmin@10.0.99.2` | MOTD and login banner before the password prompt, exec banner after login | Awareness banners |
| 2 | R1/SW1 `show banner login`, `show banner exec` (or `show running-config \| begin banner`) | Same text on both devices | Banner coverage criterion |
| 3 | Log in as `trainee`, `show privilege`, `configure terminal` | Level 1, `% Invalid input` | Training gate |
| 4 | Log in as `helpdesk`, `show privilege`, `clear counters`, `configure terminal` | Level 5, counters cleared, configuration denied | Training gate |
| 5 | Log in as `netadmin`, `show privilege` | Level 15 | Training gate |
| 6 | SW1 `show running-config \| section line con` | `exec-timeout 3 0` | Console physical control |
| 7 | SW1 `show interfaces status` | Gi1/0–Gi1/3 `disabled`, VLAN 666 | Unused jacks |
| 8 | VISITOR on Gi0/3 after the kiosk: `show interfaces status err-disabled` | Gi0/3 `psecure-violation` | Lobby control |
| 9 | SW1 `show archive log config all` | Each change with the user name, secrets hidden | Change accountability |
| 10 | Deliverables D1–D3 | All criteria measurable; D2 matches section 10; D3 timeline consistent with the logs | Program baseline |

## 10. Expected Output

Representative output; addresses, MACs and times will differ.

```text
SW1# show interfaces status
Port      Name               Status       Vlan       Duplex  Speed Type
Gi0/0     Trunk to R1 Gi0/0  connected    trunk        auto   auto RJ45
Gi0/1     Office desk A-01 - connected    10           auto   auto RJ45
Gi0/2     Wiring closet admi connected    99           auto   auto RJ45
Gi0/3     Lobby kiosk jack - err-disabled 10           auto   auto RJ45
Gi1/0     UNUSED - patch onl disabled     666          auto   auto RJ45
Gi1/1     UNUSED - patch onl disabled     666          auto   auto RJ45
Gi1/2     UNUSED - patch onl disabled     666          auto   auto RJ45
Gi1/3     UNUSED - patch onl disabled     666          auto   auto RJ45
```

```text
SW1# show logging | include PSECURE|PARSER
Dec 15 09:45:31.114: %PM-4-ERR_DISABLE: psecure-violation error detected on Gi0/3, putting Gi0/3 in err-disable state
Dec 15 09:45:31.118: %PORT_SECURITY-2-PSECURE_VIOLATION: Security violation occurred, caused by MAC address 0050.7966.6803 on port GigabitEthernet0/3.
Dec 15 09:52:04.200: %PARSER-5-CFGLOG_LOGGEDCMD: User:netadmin  logged command:interface GigabitEthernet0/3
```

```text
SW1# show archive log config all
 idx   sess           user@line      Logged command
    1     1   netadmin@vty0         |interface GigabitEthernet0/3
    2     1   netadmin@vty0         | shutdown
    3     1   netadmin@vty0         | no shutdown
```

```text
R1# show privilege
Current privilege level is 5
R1# configure terminal
              ^
% Invalid input detected at '^' marker.
```

**D2 answers (Task 4):**

| Group | Click rate | Submission rate | Report rate |
|---|---|---|---|
| Design | 17.1 % | 7.1 % | 20.0 % |
| Admin & finance | 16.7 % | 3.3 % | 30.0 % |
| Management | 5.0 % | 0.0 % | 35.0 % |
| **Total** | **15.0 %** | **5.0 %** | **25.0 %** |

Neither target is met (15.0 % > 10 %, 25.0 % < 40 %). Design needs targeted training first: highest click rate
(17.1 %) and highest submission rate (7.1 %, 5 of the 6 credential leaks) with the lowest report rate (20.0 %).

## 11. Troubleshooting Scenarios

**Fault A — Help-desk user lands at level 1 on the console**

- *Break it:* on R1 `no aaa authorization console`.
- *Symptoms:* `helpdesk` over SSH is at level 5, but at the console `show privilege` returns 1 and `clear counters` fails.
- *Diagnose:* `show running-config | include aaa authorization`; compare SSH and console logins.
- *Root cause:* IOS does not apply exec authorization to the console unless `aaa authorization console` is set.
- *Fix:* `aaa authorization console`. Training-based roles must work the same on every access path.

**Fault B — A visitor port is "secured" but the visitor still gets an address**

- *Break it:* on SW1 Gi0/3 `no switchport port-security` (keep the other port-security lines).
- *Symptoms:* VISITOR gets a DHCP lease after the kiosk; no PSECURE log message; `show port-security interface Gi0/3` shows `Port Security : Disabled`.
- *Root cause:* the `maximum`, `violation` and `sticky` lines are stored but inactive until port security is enabled on the port.
- *Fix:* `switchport port-security`. Evidence for an auditor must be the operational state, not the configuration text.

**Fault C — Banners leak internal information**

- *Break it:* set `banner login` to `Welcome to SW1, 10.0.99.2, admin = netadmin`.
- *Symptoms:* an unauthenticated SSH client on any permitted network sees the host name, address and a valid user name.
- *Diagnose:* `ssh -v netadmin@10.0.99.2` from PC-ADMIN and read the banner before the password prompt.
- *Fix:* restore the legal notice; place operational hints in `banner exec`, which only authenticated users see.

**Fault D — Unused jack comes up after a cable move**

- *Break it:* `interface GigabitEthernet1/1`, `no shutdown`, `switchport access vlan 10`.
- *Symptoms:* a device on Gi1/1 gets an office address; D1 criterion "0 unused ports connected" fails.
- *Diagnose:* `show interfaces status`, `show archive log config all` reveals who changed it and when.
- *Fix:* restore VLAN 666 and `shutdown`; the archive log shows that the change had no ticket.

## 12. Final Solution

| Program element | Device-side support | Evidence command |
|---|---|---|
| User awareness | Login, MOTD and exec banners; phishing metrics D2 | `show banner login`, D2 table |
| Training | Levels 1 / 5 / 15 follow training stage; `aaa authorization console` | `show privilege` per user |
| Physical access | Console 3-min timeout, AUX disabled, unused ports shut in VLAN 666, lobby port max 1 MAC | `show interfaces status`, `show port-security` |
| Accountability | `archive log config` with `hidekeys` | `show archive log config all` |

Configs: [R1](configs/final/R1.cfg) · [SW1](configs/final/SW1.cfg). Deliverables: D1 program matrix, D2 metrics, D3 incident table.

## 13. Lessons Learned

- A security program is people, process and physical controls; the network supports it with evidence
  (logs, banners, roles), but cannot replace a locked door or a trained user.
- Every control needs a measurable acceptance criterion and evidence — otherwise an audit cannot mark it as met.
- Report rate matters as much as click rate: one fast report lets the security team block a campaign for everyone.
- Privilege levels are a cheap way to tie access to training; centralised AAA (Labs 14-02 and 14-07) scales it.
- Physical access to a console or a live jack bypasses most network controls; timeouts, disabled ports and
  port security limit the damage when the door control fails.

> **ملاحظة:** عناصر برنامج الأمن الثلاثة (التوعية، التدريب، التحكم في الوصول المادي) ليست أوامر على الجهاز، لكن كل عنصر يحتاج دليلاً قابلاً للقياس، والجهاز يوفّر جزءاً من هذا الدليل.

### References

- Cisco IOS Security Configuration Guide — Configuring Security with Passwords, Privilege Levels and Login Usernames: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/security/m1/sec-m1-cr-book.html>
- Cisco — Configuration Change Notification and Logging (`archive log config`): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/config-mgmt/configuration/15-mt/config-mgmt-15-mt-book.html>
- NIST SP 800-50 — Building an Information Technology Security Awareness and Training Program: <https://csrc.nist.gov/pubs/sp/800/50/final>

## 14. Cleanup and Reset

1. **Re-enable the lobby port** if it is still err-disabled: `interface Gi0/3`, `shutdown`, `no shutdown`, then
   `clear port-security sticky interface GigabitEthernet0/3` to forget the learned kiosk MAC.
2. **Remove lab accounts:** `no username helpdesk`, `no username trainee`, `no privilege exec level 5 clear counters`,
   `no privilege exec level 5 show logging` on R1 and SW1.
3. **Full reset:** `write erase`, `delete flash:vlan.dat` (SW1), `crypto key zeroize rsa SSH-KEY`, then `reload`
   without saving.
4. **Emulator project:** delete the GNS3 project or Stop → Wipe → Delete the CML lab; in Packet Tracer close
   without saving or keep the `.pkt` outside the repository.
5. **Deliverables:** the badge log and metrics are fictitious lab data; delete any copy that you annotated with real
   colleague names.
