# Lab 01-09 — Enterprise AAA and Access Control Models

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-01-09-enterprise-aaa-access-control` |
| Track / Module | Security — CCNA Cybersecurity — [01 Security Concepts](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | GNS3, CML (Free fits: 7 nodes), EVE-NG, physical |
| Requirements | IOSv 15.9; Ubuntu 24.04 with FreeRADIUS 3.2 + chrony; small Linux VMs for ADMIN-PC, USER-PC, SRV01 |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 1.6.a–h |
| Validation status | Static review of the IOS part (not tested on a device). The FreeRADIUS policy (users file, `lab0109_abac`, `logintime`) was executed with FreeRADIUS 3.2.5 and `radclient` while writing the lab — that output is real. IOS output is representative |

## 1. Objective

- Implement **AAA** for device administration: authentication against RADIUS with local fallback, authorization of
  a role, accounting of sessions (1.6 and the AAA framework behind it).
- Show each access control model with a working control and say who decides access in each:
  **nondiscretionary / RBAC** (role returned by RADIUS, enforced by IOS views and privilege levels),
  **MAC-like levels** (privilege levels as centrally assigned clearances), **rule-based** (ACL),
  **time-based** (ACL time-range and RADIUS `Login-Time`), **ABAC** (subject + resource + environment
  attributes in a RADIUS policy), and contrast them with **DAC** (owner-granted access on SRV01).
- Test the policy *before* touching the router (`radclient`), then verify on R1 and troubleshoot five faults.

## 2. Scenario

An audit found that all network staff share one local `admin` account on the routers, help desk staff can change
configuration, and the auditors log in from anywhere at any time. Policy now says: network administrators get full
access; help desk may only look at interfaces, clear counters and ping, on weekdays 08:00–18:00; auditors may only
read configuration and logs, only on R1 and only from the admin workstation; leavers are disabled but kept for the
audit trail. Users may reach the intranet server's web site at any time and its SSH service only in business hours.

## 3. Required Devices

| Device | Platform | Role |
|---|---|---|
| R1 | IOSv 15.9 | Gateway and policy enforcement point (RADIUS client) |
| RAD01 | Ubuntu Server 24.04, FreeRADIUS 3.2, chrony | Policy decision point, NTP and syslog |
| ADMIN-PC | Ubuntu 24.04, `freeradius-utils`, `openssh-client` | Administrator workstation |
| USER-PC | Ubuntu / Alpine | User workstation |
| SRV01 | Ubuntu Server 24.04, nginx, openssh-server | Intranet server |
| SW-USERS, SW-MGMT | Unmanaged switch | Segments |

## 4. Topology

```mermaid
flowchart LR
    UPC["USER-PC<br/>10.0.10.10"] --- SWU["SW-USERS"]
    SWU ---|"Gi0/0 10.0.10.1<br/>ACL USERS-IN in"| R1["R1 (IOSv)<br/>PEP: views, ACLs, AAA"]
    R1 ---|"Gi0/2 10.0.100.1"| SRV["SRV01<br/>10.0.100.10<br/>https, ssh"]
    R1 ---|"Gi0/1 10.0.99.1"| SWM["SW-MGMT"]
    SWM --- APC["ADMIN-PC<br/>10.0.99.10"]
    SWM --- RAD["RAD01 10.0.99.20<br/>FreeRADIUS = PDP<br/>NTP, syslog"]
```

```mermaid
sequenceDiagram
    participant A as ADMIN-PC (hank)
    participant R as R1 (PEP)
    participant S as RAD01 (PDP)
    A->>R: SSH login hank
    R->>S: Access-Request (User-Name, password, NAS-IP 10.0.99.1, Calling-Station-Id)
    S->>S: users file → role · logintime → hours · lab0109_abac → attributes
    S-->>R: Access-Accept + Cisco-AVPair shell:cli-view-name=HELPDESK
    R->>R: authorization exec → place session in view HELPDESK
    R->>S: Accounting-Request Start (session-id)
    A->>R: show running-config → "Invalid input" (not in view)
```

## 5. IP Addressing Table

| Device | Interface | Address | Gateway |
|---|---|---|---|
| R1 | Gi0/0 / Gi0/1 / Gi0/2 | 10.0.10.1/24 / 10.0.99.1/24 / 10.0.100.1/24 | — |
| RAD01 | eth0 | 10.0.99.20/24 | 10.0.99.1 |
| ADMIN-PC | eth0 | 10.0.99.10/24 | 10.0.99.1 |
| USER-PC | eth0 | 10.0.10.10/24 | 10.0.10.1 |
| SRV01 | eth0 | 10.0.100.10/24 | 10.0.100.1 |

## 6. VLAN Table

Not used — each segment is a routed interface on R1 with an unmanaged switch.

## 7. Configuration Files

| File | Device | Purpose |
|---|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg) | R1 | Starting point: addressing and one shared local account |
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | AAA, CLI views, NTP, time-range, ACLs, logging |
| [configs/freeradius/clients-lab0109.conf](configs/freeradius/clients-lab0109.conf) | RAD01 | RADIUS clients R1 and ADMIN-PC |
| [configs/freeradius/authorize-lab0109](configs/freeradius/authorize-lab0109) | RAD01 | Users, roles, login hours, disabled leaver |
| [configs/freeradius/policy-lab0109](configs/freeradius/policy-lab0109) | RAD01 | ABAC policy `lab0109_abac` |
| [scripts/radclient-tests.sh](scripts/radclient-tests.sh) | ADMIN-PC | Six policy test cases (secret and password read from the terminal) |

Every secret is the placeholder `CHANGE_ME_LAB_ONLY`; replace it with your own lab values before you start.

## 8. Implementation Steps

**Task 1 — Baseline (DAC and the problem)**

1. Load `configs/initial/R1.cfg`. Log in with the shared account and note what you can do (everything).
2. On SRV01 create `/srv/reports/q4.txt` owned by `hank` with mode `640`, then `sudo -u hank chmod 644 /srv/reports/q4.txt`.
   This is **DAC**: the owner decided to share the file with everyone. Record why that is a problem for
   regulated data and why the router policy below must *not* work this way.

**Task 2 — RAD01: the policy decision point**

```bash
sudo apt install -y freeradius freeradius-utils chrony
sudo tee -a /etc/freeradius/3.0/clients.conf < clients-lab0109.conf
sudo sed -i '1r authorize-lab0109' /etc/freeradius/3.0/mods-config/files/authorize   # or paste at the top
sudo cp policy-lab0109 /etc/freeradius/3.0/policy.d/lab0109
sudo sed -i '0,/^\tfiles$/s//\tfiles\n\tlab0109_abac/' /etc/freeradius/3.0/sites-available/default
grep -n -A1 '^\tfiles$' /etc/freeradius/3.0/sites-available/default | head -2   # files, then lab0109_abac
grep -n 'logintime' /etc/freeradius/3.0/sites-available/default                 # must be active in authorize
echo 'allow 10.0.99.0/24' | sudo tee /etc/chrony/conf.d/lab.conf && sudo systemctl restart chrony
sudo freeradius -CX | tail -1          # Configuration appears to be OK
sudo systemctl stop freeradius && sudo freeradius -X | tee ~/radiusd-X.log   # debug mode for the lab
```

**Task 3 — Test the policy before the router (ADMIN-PC)**

`./radclient-tests.sh 10.0.99.20` (enter the shared secret and the lab password). Compare each result with the
policy in section 2. Then rerun with a wrong password and look at the `Reply-Message` — what does a rejected
attacker learn?

**Task 4 — R1: the policy enforcement point**

1. Paste `configs/final/R1.cfg` section by section; `crypto key generate rsa modulus 2048`.
2. Read the comments at the top: which line implements which model?
3. Make sure the clock is right: `show ntp associations`, `show clock` — the time-range depends on it.

**Task 5 — Verify each model**

| Model | Test | Expected |
|---|---|---|
| RBAC / nondiscretionary | SSH as `nina`, `hank`, `audrey` from ADMIN-PC; `show privilege`, `show parser view`; try `configure terminal` as hank | nina level 15; hank in view HELPDESK, `configure` rejected; audrey in view AUDIT |
| MAC-like levels | As nina: `show privilege`; as hank: `enable 15` is impossible without the enable secret | Level is a clearance set centrally, not chosen by the user |
| Rule-based | From USER-PC: `curl -k https://10.0.100.10`, `ssh 10.0.99.1`; on R1 `show access-lists USERS-IN` | Web OK; SSH to R1 dropped (matches the `deny … 10.0.99.0` line with `log`) |
| Time-based (network) | `show time-range`; SSH to SRV01 from USER-PC in and out of hours (change `periodic` to test) | Entry shows `(active)` / `(inactive)` |
| Time-based (identity) | Ask: what happens to hank at 18:05? Check `Session-Timeout` in `radiusd -X` | Reject outside hours; inside hours a Session-Timeout until 18:00 |
| ABAC | SSH as audrey from USER-PC (after temporarily allowing it in VTY-MGMT-ONLY) | Access-Reject "auditor must connect from ADMIN-PC" |
| Accounting | `show aaa sessions`, RAD01 `/var/log/freeradius/radacct/10.0.99.1/detail-*` | Start/Stop with `Acct-Session-Id` per login |

**Task 6 — Who decides?**

Fill a table with columns *model / who grants access / where enforced / where decided / example in this lab* for
DAC, MAC, nondiscretionary, RBAC, rule-based, time-based, ABAC.

## 9. Verification

| # | Success criterion | Command |
|---|---|---|
| 1 | All six `radclient` tests match section 10 | `./radclient-tests.sh 10.0.99.20` |
| 2 | nina = privilege 15; hank and audrey land in their views and cannot enter configuration mode | `show privilege`, `show parser view` |
| 3 | R1 accepts SSH only from 10.0.99.0/24 | `show access-lists VTY-MGMT-ONLY` counters |
| 4 | USER-PC: HTTPS to SRV01 works; SSH to SRV01 only while `BUSINESS-HOURS` is active; nothing reaches 10.0.99.0/24 | `show access-lists USERS-IN`, `show time-range` |
| 5 | One accounting Start and Stop per session | `show aaa sessions`, radacct detail file |
| 6 | Local `breakglass` works only when RAD01 is stopped | Stop freeradius, log in, start it again |

## 10. Expected Output

Real output from FreeRADIUS 3.2.5 with the lab files (run on a Tuesday at 13:38 UTC):

```text
$ ./radclient-tests.sh 127.0.0.1         # test client = localhost
T1 nina from ADMIN-PC to R1        Access-Accept  Cisco-AVPair = "shell:priv-lvl=15" Reply-Message = "role=netadmin"
T2 hank from ADMIN-PC to R1        Access-Accept  Cisco-AVPair = "shell:cli-view-name=HELPDESK" Reply-Message = "role=helpdesk"
T3 audrey from ADMIN-PC to R1      Access-Accept  Cisco-AVPair = "shell:cli-view-name=AUDIT" Reply-Message = "role=auditor"
T4 audrey from a user PC to R1     Access-Reject  Reply-Message = "ABAC deny: auditor must connect from ADMIN-PC"
T5 audrey to another NAS           Access-Reject  Reply-Message = "ABAC deny: auditor may log in to R1 only"
T6 oldeng (leaver)                 Access-Reject  Reply-Message = "account disabled - HR-2026-118"

$ ./radclient-tests.sh 127.0.0.1         # wrong password
T1 nina from ADMIN-PC to R1        Access-Reject  Reply-Message = "role=netadmin"
T2 hank from ADMIN-PC to R1        Access-Reject  Reply-Message = "role=helpdesk"

# radiusd -X, T4 (excerpt)
(3)     policy lab0109_abac {
(3)       if (&User-Name == "audrey")  -> TRUE
(3)         if (&NAS-IP-Address != 10.0.99.1)  -> FALSE
(3)         if (!&Calling-Station-Id || &Calling-Station-Id !~ /^10\.0\.99\.10$/)  -> TRUE
(3)           [reject] = reject
(3)     } # policy lab0109_abac = reject

# radiusd -X, hank inside business hours
(1) logintime: Checking Login-Time
(1) logintime: Login within allowed time-slot, 15780 seconds left in this session
(1) logintime: reply:Session-Timeout set to 15780

# radiusd -X, hank on a Saturday (server clock shifted with faketime)
(0) logintime: Checking Login-Time
(0)     [logintime] = userlock
(0)   } # authorize = userlock
(0) Using Post-Auth-Type Reject
```

The wrong-password run shows a real weakness of this users file: the role text in `Reply-Message` is returned even
in an Access-Reject, so a password guesser learns which accounts are administrators. Remove role text from
`Reply-Message` (or filter it in `attr_filter.access_reject`) in production.

Representative IOS output:

```text
R1# show parser view all
Views/SuperViews Present in System:
 HELPDESK
 AUDIT

hank@ADMIN-PC$ ssh hank@10.0.99.1
R1> show parser view
Current view is 'HELPDESK'
R1> configure terminal
            ^
% Invalid input detected at '^' marker.

R1# show time-range
time-range entry: BUSINESS-HOURS (active)
   periodic weekdays 8:00 to 18:00
   used in: IP ACL entry

R1# show access-lists USERS-IN
Extended IP access list USERS-IN
    10 permit tcp 10.0.10.0 0.0.0.255 host 10.0.100.10 eq 443 (37 matches)
    20 permit tcp 10.0.10.0 0.0.0.255 host 10.0.100.10 eq 22 time-range BUSINESS-HOURS (active) (12 matches)
    30 permit udp 10.0.10.0 0.0.0.255 host 10.0.100.10 eq domain
    40 permit icmp 10.0.10.0 0.0.0.255 any echo (4 matches)
    50 deny ip 10.0.10.0 0.0.0.255 10.0.99.0 0.0.0.255 log (3 matches)
    60 deny ip any any log
```

## 11. Troubleshooting Scenarios

Apply one fault at a time on the working lab.

| # | Fault | Symptom |
|---|---|---|
| T1 | On R1 change `key` under `radius server RAD01` to a different value | Every RADIUS user is rejected; only `breakglass` works when RAD01 is stopped |
| T2 | Remove `authorization exec VTY-AUTHZ` from `line vty 0 4` | nina logs in at privilege 1; hank and audrey get full user EXEC instead of their views |
| T3 | Remove `ntp server 10.0.99.20` and set `clock set 23:00:00 26 Dec 2026` | SSH from USER-PC to SRV01 is blocked during the working day |
| T4 | In `policy.d/lab0109` change the Calling-Station-Id regex to `/^10\.0\.99\./` and restart freeradius | A `radclient` test for audrey with Calling-Station-Id `10.0.99.30` (any host on the management subnet) is accepted |
| T5 | Reorder USERS-IN so that `deny ip any any log` is sequence 5 | Users lose web access to SRV01; counters only grow on the deny line |

<details><summary>Answer key</summary>

| # | Evidence | Root cause | Fix |
|---|---|---|---|
| T1 | `radiusd -X` warns that the shared secret may be incorrect / password decrypts to garbage; `debug radius authentication` on R1 shows Access-Reject | Shared secret mismatch between NAS and server | Same `key` on R1 as `secret` in `clients.conf`; restart freeradius |
| T2 | `show privilege` = 1; RADIUS still sends the AV-pair (`radiusd -X`) but R1 ignores it | Authorization (the "A" that applies the role) not applied to the lines | Re-add `authorization exec VTY-AUTHZ` under the vty lines |
| T3 | `show clock` wrong; `show time-range` → `(inactive)` | Time-based controls are only as good as the device clock | Restore NTP, `show ntp associations`, check the time zone |
| T4 | `radiusd -X` shows the regex `-> FALSE` for `!~` with 10.0.99.30 | Over-broad attribute condition: the subnet, not the admin workstation, now satisfies the rule | Exact match `^10\.0\.99\.10$`; keep negative test cases (T4/T5 in the script) and run them after every policy change |
| T5 | `show access-lists USERS-IN` — the deny line is first | ACLs are first-match, top-down (rule-based) | Delete and re-add the entry with a high sequence number (`60 deny ip any any log`) |

</details>

## 12. Final Solution

| Model | Who grants access | Decided at | Enforced at | In this lab |
|---|---|---|---|---|
| DAC | Resource owner | Owner (file mode) | SRV01 kernel | `chmod 644` by hank |
| MAC (MAC-like levels) | Central authority via labels/clearances | RAD01 (`priv-lvl`) | R1 privilege levels | Commands labelled 0–15; clearance from RADIUS |
| Nondiscretionary | Central authority, users cannot delegate | RAD01 | R1 | All router access |
| RBAC | Role assignment | RAD01 users file | R1 views | netadmin / helpdesk / auditor |
| Rule-based | Administrator-written rules for everyone | R1 ACL | R1 interface | `USERS-IN`, `VTY-MGMT-ONLY` |
| Time-based | Rules with time conditions | R1 time-range; RAD01 `Login-Time` | R1, RAD01 | SSH to SRV01, hank's hours |
| ABAC | Policy on subject, resource and environment attributes | RAD01 `lab0109_abac` | R1 (Accept/Reject) | auditor: user + NAS + source address |

AAA: authentication (RADIUS then local), authorization (`aaa authorization exec` applies the role), accounting
(`aaa accounting exec` Start/Stop to RAD01, `archive log config` for configuration changes). RADIUS cannot authorise
or account for individual commands on IOS; per-command control needs TACACS+.

## 13. Lessons Learned

- Separate the policy decision point (RADIUS) from the policy enforcement point (R1): one place to change who may do
  what, many devices that enforce it.
- Authorization is a separate switch on IOS: without `authorization exec` the role is silently ignored.
- Time-based controls need trusted time; ABAC rules need exact attribute conditions and tests.
- Rejects should reveal nothing about accounts.
- DAC is convenient but lets owners leak data; centrally controlled models scale for regulated environments.

## 14. Cleanup and Reset

1. R1: `configure replace` with the initial configuration (or erase and reload with `configs/initial/R1.cfg`).
2. RAD01: remove the lab lines from `clients.conf` and the top of `mods-config/files/authorize`, delete
   `policy.d/lab0109`, remove `lab0109_abac` from `sites-available/default`, `sudo freeradius -CX`, then
   `sudo systemctl start freeradius`; delete `/var/log/freeradius/radacct/10.0.99.1/`.
3. SRV01: `sudo rm -rf /srv/reports`. Shut down the lab nodes.
