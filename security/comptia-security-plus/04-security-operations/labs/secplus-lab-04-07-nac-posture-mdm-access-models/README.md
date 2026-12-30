# Lab 04-07 — NAC Posture, MDM Compliance and Access Control Models

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-04-07-nac-posture-mdm-access-models` |
| Track / Module | Security — CompTIA Security+ — [04 Security Operations](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 240 minutes |
| Platforms | GNS3, CML, VirtualBox |
| Requirements | FreeRADIUS 3.2 (rlm_ldap, rlm_passwd), OpenLDAP, step-ca, Fleet/osquery or Headwind MDM on Ubuntu 24.04 (free); Cisco IOSvL2 15.2 (licensed CML image); Windows 11 Enterprise evaluation; Python 3 |
| Exam mapping | CompTIA Security+ SY0-801 — 4.1.b, 4.1.g, 4.1.m, 4.2.d, 4.2.e, 4.5.b, 4.5.f, 4.5.h, 4.5.i |
| Validation status | Static review of the switch, RADIUS and client procedure. `posture_eval.py` and `jit_access.py` were executed against the lab data while writing the lab; that output is real. IOS, FreeRADIUS, step-ca and Fleet output is representative |

## 1. Objective

- Replace password-based PEAP with **EAP-TLS** using device certificates bound to the asset record (4.1.m, 4.2.d).
- Assign VLANs by **role** from LDAP groups (RBAC) and keep **MAB** devices restricted (4.5.h, 4.1.b).
- Evaluate **endpoint posture** from endpoint/MDM data and move non-compliant devices to quarantine with
  **RADIUS Change of Authorization** (4.1.m, 4.1.g, 4.2.e).
- Apply **time-based** access for a third-party account and **just-in-time** privileged access with approval and
  expiry (4.5.f, 4.5.h).
- Show how **permission assignment** through groups and **technical vs administrative policies** fit together (4.5.b, 4.5.i).
- Diagnose five injected faults with measurable success criteria.

## 2. Scenario

Lab 04-04 put PEAP on the office switch. Auditors now ask for three things: no shared passwords for network access,
proof that only healthy, managed devices reach finance systems, and no standing domain-admin rights. Finance users
must land in their own VLAN; a vendor may log in only during office hours; admins get rights for two hours on approval.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Free option |
|---|---|---|---|---|
| ASW2 | 802.1X + CoA | Cisco IOSvL2 15.2 | 1 / 768 MB | Licensed CML image |
| RAD01 | FreeRADIUS with LDAP and posture file | Ubuntu Server 24.04 | 1 / 1 GB | Yes |
| LDAP01 | Groups `finance`, `sales` | Ubuntu Server 24.04 + OpenLDAP | 1 / 1 GB | Yes |
| CA01 | Device certificates | Ubuntu Server 24.04 + step-ca | 1 / 1 GB | Yes |
| FLEET01 | Endpoint inventory/posture (osquery) | Ubuntu Server 24.04 + Fleet | 2 / 4 GB | Yes |
| CL01 / CL02 | Compliant / non-compliant clients | Windows 11 Enterprise evaluation | 2 / 4 GB each | Evaluation |
| SRV-APP01 | Time-based and JIT target | Ubuntu Server 24.04 | 1 / 1 GB | Yes |
| FW01 | Routing, VLAN 30 limited to remediation servers | Ubuntu Server 24.04 | 1 / 1 GB | Yes |

## 4. Topology

```mermaid
flowchart LR
    CL01["CL01 (cert, compliant)"] ---|"Gi0/1"| ASW2["ASW2<br/>mgmt 10.0.99.12<br/>CoA port 3799"]
    CL02["CL02 (cert, BitLocker off)"] ---|"Gi0/2"| ASW2
    ASW2 ===|"Gi0/0 trunk 10,20,30,99"| FW01["FW01"]
    FW01 --- SW(("SERVERS 10.0.110.0/24"))
    SW --- RAD01["RAD01 10.0.110.20"]
    SW --- LDAP01["LDAP01 10.0.110.15"]
    SW --- CA01["CA01 10.0.110.25 step-ca"]
    SW --- FLEET01["FLEET01 10.0.110.60 Fleet/osquery"]
    SW --- APP["SRV-APP01 10.0.110.40"]
    FLEET01 -. "posture reports" .-> RAD01
    RAD01 -. "CoA reauthenticate" .-> ASW2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway |
|---|---|---|---|
| FW01 | ens4.10 / .20 / .30 / .99, ens5 | 10.0.10.1 / 10.0.20.1 / 10.0.30.1 / 10.0.99.1 / 10.0.110.1 (/24) | — |
| ASW2 | Vlan99 | 10.0.99.12/24 | 10.0.99.1 |
| CL01, CL02 | Ethernet0 | DHCP in the assigned VLAN | .1 of that VLAN |
| RAD01 / LDAP01 / CA01 / FLEET01 / SRV-APP01 | ens3 | 10.0.110.20 / .15 / .25 / .60 / .40 (/24) | 10.0.110.1 |

## 6. VLAN Table

| VLAN | Name | Subnet | Who lands here | FW01 policy |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | Compliant users not in finance | Normal user rules |
| 20 | FINANCE | 10.0.20.0/24 | Compliant members of `cn=finance` | May reach the finance app |
| 30 | QUARANTINE | 10.0.30.0/24 | Failed auth, non-compliant posture, MAB | Only FLEET01, WSUS/update mirror, DNS |
| 99 | MGMT | 10.0.99.0/24 | Switch management | Admin jump host only |

## 7. Configuration Files

| File | Where | Purpose |
|---|---|---|
| [configs/final/ASW2.cfg](configs/final/ASW2.cfg) | ASW2 | 802.1X/MAB, quarantine default, CoA (`aaa server radius dynamic-author`) |
| [configs/initial/freeradius-post-auth.unlang](configs/initial/freeradius-post-auth.unlang) | RAD01 | Starting point: everybody VLAN 10 |
| [configs/final/freeradius-post-auth.unlang](configs/final/freeradius-post-auth.unlang) | RAD01 | Posture override, LDAP-group VLANs |
| [data/posture-reports.json](data/posture-reports.json), [scripts/posture_eval.py](scripts/posture_eval.py) | RAD01 / FLEET01 | Posture policy, posture file, CoA commands |
| [scripts/jit_access.py](scripts/jit_access.py) | SRV-APP01 / admin host | JIT grants with approval and expiry |
| [configs/final/time.conf](configs/final/time.conf) | SRV-APP01 | `pam_time` rule for the vendor account |

## 8. Implementation Steps

**Task 1 — Device certificates tied to assets (4.2.d, 4.1.m)**

1. On CA01 initialise step-ca (`step ca init`), create a provisioner for devices, and issue a certificate whose
   subject is the FQDN and whose SAN contains the asset ID: `step ca certificate cl01.corp.example.com cl01.crt cl01.key --san A-0004`.
2. Record the certificate serial and expiry in the CMDB entry of CL01 (assignment/accounting). Import the cert and
   CA chain on CL01 (machine store) and CL02.
3. Configure FreeRADIUS `mods-enabled/eap` for EAP-TLS with `ca_file` = the step-ca root and `check_cert_cn`.

**Task 2 — Role-based VLANs from LDAP (4.5.h, 4.5.b)**

1. Enable `rlm_ldap` (server `ldaps://10.0.110.15`, read-only bind account) and group checks.
2. Install `configs/final/freeradius-post-auth.unlang` (compare with the initial file), plus the dictionary entry and
   the `passwd posture` module described in its header.
3. Load `ASW2.cfg`. Authenticate CL01 as a member of `sales` → VLAN 10; add the user to `finance` → after
   re-authentication VLAN 20. Permissions follow **group membership**, not individual port settings.

**Task 3 — Posture and quarantine (4.1.m, 4.1.g, 4.2.e)**

1. On FLEET01 enrol both clients (osquery agent) and query `bitlocker_info`, `windows_security_center`, `patches`; in a
   Headwind MDM setup the same data comes from the device's compliance report. Export to the format of
   `data/posture-reports.json`.
2. `python3 scripts/posture_eval.py data/posture-reports.json --posture-file /var/lib/posture/posture.db`.
3. Export the CoA secret (`read -rs COA_SECRET; export COA_SECRET`) and run the printed `radclient` command for CL02.
   `show authentication sessions interface Gi0/2 details` now shows VLAN 30.
4. Fix CL02 (enable BitLocker, update signatures and patches), re-run the evaluation and CoA → VLAN 20 or 10.

**Task 4 — Time-based access for a third party (4.5.f, 4.5.h)**

1. On SRV-APP01 install `configs/final/time.conf` and add `account required pam_time.so` to `/etc/pam.d/sshd`.
2. Test with `faketime` or by changing the VM clock in an isolated lab: an SSH login by `ext-vendor1` on Saturday is
   refused (`journalctl -u ssh` shows `pam_time` denial). Also set an account expiry: `sudo chage -E 2027-03-31 ext-vendor1`.

**Task 5 — Just-in-time privileged access (4.5.f, 4.5.h, 4.5.i)**

1. `export JIT_STORE=/var/lib/jit/store.json` and request a grant:
   `python3 scripts/jit_access.py request adm-jdoe domain-admins 480 --approver jdoe-manager --ticket CHG-2041`.
2. Try a self-approval and a non-eligible group; then `expire` after the window (`--now` lets you simulate time).
3. Schedule expiry every minute: `* * * * * /usr/bin/python3 /opt/jit/jit_access.py expire` in root's crontab.
4. Write the **administrative policy** ("privileged rights only through an approved, time-limited request linked to a
   change ticket") next to its **technical** enforcement (the script / a PAM tool, and group membership audit).

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | CL01 authenticates with EAP-TLS (no password) and the cert serial is in the CMDB | `freeradius -X` shows `EAP-TLS`, CMDB entry |
| 2 | `sales` member → VLAN 10, `finance` member → VLAN 20 | `show authentication sessions ... details` |
| 3 | CL02 non-compliant → VLAN 30 within 30 s of the CoA; back to its role VLAN after remediation | Switch output, posture file |
| 4 | `ext-vendor1` refused outside Mon–Fri 08:00–18:00; account expires 2027-03-31 | `journalctl`, `chage -l` |
| 5 | JIT grant capped at 120 min, self-approval and non-eligible group denied, grant revoked at expiry | Script output and log |
| 6 | All five faults in section 11 found and fixed | Answer key comparison |

## 10. Expected Output

Real output while writing the lab:

```text
$ python3 scripts/posture_eval.py data/posture-reports.json
cl01.corp.example.com    jdoe         COMPLIANT    all checks passed
cl02.corp.example.com    asmith       NONCOMPLIANT AV signatures <= 3 days; disk encrypted; patched within 30 days
   CoA: echo "Calling-Station-Id=52-54-00-00-00-51,Cisco-AVPair=\"subscriber:command=reauthenticate\"" | radclient -x 10.0.99.12:3799 coa "$COA_SECRET"
lnx02.corp.example.com   ext-vendor1  NONCOMPLIANT antivirus running; AV signatures <= 3 days; host firewall on; managed (MDM/endpoint agent)
   CoA: echo "Calling-Station-Id=52-54-00-00-00-61,Cisco-AVPair=\"subscriber:command=reauthenticate\"" | radclient -x 10.0.99.12:3799 coa "$COA_SECRET"
posture states written to posture.db (90 bytes)
$ cat posture.db
52-54-00-00-00-50	compliant
52-54-00-00-00-51	noncompliant
52-54-00-00-00-61	noncompliant

$ python3 scripts/jit_access.py request adm-jdoe domain-admins 480 --approver jdoe-manager --ticket CHG-2041 --now 2026-12-30T09:00:00
GRANT adm-jdoe -> domain-admins for 120 min (until 11:00), approved by jdoe-manager, CHG-2041
$ python3 scripts/jit_access.py request adm-jdoe domain-admins 60 --approver adm-jdoe --ticket CHG-2042 --now 2026-12-30T09:05:00
DENY approver missing or same as requester (separation of duties)
$ python3 scripts/jit_access.py request adm-jdoe finance-share 60 --approver x --ticket CHG-1 --now 2026-12-30T09:06:00
DENY finance-share is not JIT-eligible
$ python3 scripts/jit_access.py expire --now 2026-12-30T11:01:00
REVOKE adm-jdoe -> domain-admins (expired 2026-12-30T11:00:00)
```

Representative switch output after the CoA:

```text
ASW2# show authentication sessions interface Gi0/2 details
            Interface:  GigabitEthernet0/2
          MAC Address:  5254.0000.0051
            User-Name:  cl02.corp.example.com
               Status:  Authorized
       Vlan Group:  Vlan: 30
      Method status list:
       Method           State
       dot1x            Authc Success
```

## 11. Troubleshooting Scenarios

Inject the faults one at a time (or have a partner inject them) and use the success criteria to prove the fix.

| # | Fault to inject | Symptom |
|---|---|---|
| T1 | ASW2 `aaa server radius dynamic-author` client set to 10.0.110.21 | `radclient` gets no answer (timeout); CL02 stays in VLAN 20 |
| T2 | step-ca root not in FreeRADIUS `ca_file` (intermediate only, or wrong file) | `freeradius -X`: `TLS Alert ... unknown ca`; clients fall to VLAN 30 |
| T3 | `authentication event server dead action authorize vlan 10` replaced with `... vlan 20` | When RAD01 is stopped, every device (even unknown ones) gets the FINANCE VLAN |
| T4 | Posture file written with `:` MAC format (`52:54:00:...`) | Non-compliant devices are never quarantined; no `Posture-State` in debug |
| T5 | `jit_access.py expire` cron job missing | Grants stay in the store after the window — standing privilege again |

<details><summary>Answer key</summary>

| # | Diagnosis | Root cause | Fix / lesson |
|---|---|---|---|
| T1 | `show run | section dynamic-author`, `debug radius` on ASW2 | CoA accepted only from the configured client address | Set the client to RAD01 10.0.110.20 with the matching key; test CoA after every RADIUS change |
| T2 | `openssl verify -CAfile ca.pem cl01.crt` on RAD01 | Trust chain incomplete | Put root (and intermediate) in `ca_file`/`ca_path`; monitor certificate expiry |
| T3 | `show run int Gi0/1`; stop RAD01 and test | Fail-open into a privileged VLAN | Fail-open, if needed at all, only into a low-privilege VLAN; decide failure modes deliberately |
| T4 | `freeradius -X` shows `Calling-Station-Id = "52-54-00-00-00-51"` | Key format mismatch | Normalise identifiers in one format (the script uses the IOS format) |
| T5 | `crontab -l`, `jit_access.py show` | Expiry is part of the control | Monitor that revocations happen; alert on grants past their `until` time |

</details>

## 12. Final Solution

Devices authenticate with EAP-TLS certificates issued by step-ca and recorded in the CMDB. FreeRADIUS places users
by LDAP group (finance VLAN 20, others VLAN 10) unless posture data marks the device non-compliant, in which case a CoA
moves it to the quarantine VLAN 30, where FW01 allows only remediation services. MAB devices and failures also land in
VLAN 30, and a RADIUS outage fails open only to the low-privilege USERS VLAN. The vendor can sign in only in office
hours until the account expires; domain-admin rights exist only as approved, time-limited JIT grants. Files:
[configs/final](configs/final), [scripts](scripts), [data](data).

## 13. Lessons Learned

- Certificates remove shared secrets from network access and give each device an identity tied to the inventory.
- Posture without enforcement (CoA, conditional access) is only a report.
- Role-based assignment scales; per-port or per-user exceptions become permanent privilege.
- Failure modes are policy decisions: fail open to the least-privileged segment, never to the most-privileged.
- JIT access removes standing privilege — but only if expiry is monitored as carefully as the grant.

## 14. Cleanup and Reset

1. ASW2: `write erase` and reload (or delete the node).
2. RAD01: restore `configs/initial/freeradius-post-auth.unlang`, remove the `posture` module, dictionary entry and
   `/var/lib/posture/posture.db`; restart FreeRADIUS.
3. CA01: revoke the lab certificates (`step ca revoke <serial>`) and remove them from CL01/CL02.
4. SRV-APP01: remove `pam_time` from `/etc/pam.d/sshd`, restore `/etc/security/time.conf`, delete the JIT store and cron job.
5. FLEET01: unenrol the clients. Or revert all VMs to clean checkpoints.
