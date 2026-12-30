# Lab 03-12 — Architecture Review Fault Hunt: Models, Zones, Secure Access, Identity and Failure Modes

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-03-12-architecture-review-fault-hunt` |
| Track / Module | Security — CompTIA Security+ — [03 Security Architecture](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Any Linux VM (VirtualBox, Hyper-V, VMware Workstation) or a physical Linux host |
| Requirements | Ubuntu 24.04 (free) with Python 3, nftables, openssh-server (for `sshd -T`), PyYAML optional |
| Exam mapping | CompTIA Security+ SY0-801 — 3.1 (3.1.a, 3.1.b, 3.1.c), 3.2 (3.2.a, 3.2.c, 3.2.d, 3.2.e) |
| Validation status | `review_lint.py`, `nft -c` on the firewall file and `sshd -T` on the bastion file were executed on Ubuntu 24.04 (OpenSSH 9.6p1) while writing the lab; their outputs are real. The review itself is a paper exercise; the answer key is the author's assessment |

## 1. Objective

- Review a complete design package — architecture model, zones, firewall, bastion, VPN, accounts, failure modes —
  the way an architecture board does (3.1, 3.2).
- Combine **tool output** (mechanical findings) with **design judgement** (what no linter can decide): data
  sovereignty, proprietary lock-in, single points of failure, device placement, OT segmentation, failure modes
  that endanger people (3.1.a–c, 3.2.a, 3.2.e).
- Assess **secure access** (VPN, vendor remote access, bastion, least privilege) and **identity** (shared, service
  and vendor accounts) (3.2.c, 3.2.d).
- Produce a prioritised findings report with evidence and fixes, and a corrected package that passes the linter.

Legal and ethics note: this is a document review of a fictional organisation. Apply the same method only to systems
you are authorised to assess.

## 2. Scenario

"Clinic North" is a new outpatient clinic: staff PCs, vendor-managed medical devices, a file server, an EHR as SaaS
and backups in object storage. A consultant submitted design package v0.9 in `package/`. You are the reviewer. The
board meets tomorrow and needs a go/no-go with the top risks.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| REV01 | Ubuntu 24.04 VM or host | Review workstation with nftables and OpenSSH for syntax/effective-config checks | Yes |

## 4. Topology

Topology as drawn in the design package (findings not marked):

```mermaid
flowchart LR
    NET["Internet"] --- FW["fw01 (single)<br/>nftables + WireGuard"]
    FW --- CORE["sw-core (single)"]
    CORE --- U["users 10.30.10.0/24<br/>+ bastion"]
    CORE --- IPS["ips01 inline"] --- MED["medical 10.30.20.0/24<br/>pumps, imaging"]
    CORE --- SRV["servers 10.30.100.0/24<br/>fs01"]
    CORE --- MG["mgmt 10.30.99.0/24"]
    FW -. "wg0 10.30.200.0/24<br/>staff + imaging vendor" .- REM["Remote users / vendor"]
    FW --- EHR["EHR SaaS (VendorX, us-east)"]
    FW --- BAK["Backup object storage (eu-central)"]
```

## 5. IP Addressing Table

| Zone | Network | Contents |
|---|---|---|
| outside | 203.0.113.0/29 | fw01 public address |
| users | 10.30.10.0/24 | Staff PCs, bastion |
| medical | 10.30.20.0/24 | Infusion pumps, imaging modality (OT) |
| servers | 10.30.100.0/24 | fs01 |
| mgmt | 10.30.99.0/24 | Switch/firewall management |
| vpn | 10.30.200.0/24 | Staff laptops .11+, vendor .50 |

## 6. VLAN Table

| VLAN | Zone |
|---|---|
| 10 | users |
| 20 | medical |
| 99 | mgmt |
| 100 | servers |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [package/design.yaml](package/design.yaml) | Model, cloud services, zones, devices with HA/power/failure modes, remote access |
| [package/fw01.nft](package/fw01.nft) | Firewall ruleset |
| [package/sshd-bastion.conf](package/sshd-bastion.conf) | Bastion SSH settings |
| [package/wg0-fw01.conf](package/wg0-fw01.conf) | WireGuard peers |
| [package/accounts.csv](package/accounts.csv) | Accounts and groups |
| [scripts/review_lint.py](scripts/review_lint.py) | Mechanical lint (deliberately incomplete) |

## 8. Implementation Steps

**Task 1 — Read before running tools.** Read `design.yaml` completely and write first impressions per area:
model and cloud, availability and power, zones and placement, remote access, identity, failure modes.

**Task 2 — Mechanical checks.**

```bash
python3 scripts/review_lint.py package
sudo nft -c -f package/fw01.nft                                  # syntax only - valid is not secure
sudo sshd -T -f <(printf 'HostKey /etc/ssh/ssh_host_ed25519_key\n'; cat package/sshd-bastion.conf) | \
  grep -E '^(permitrootlogin|passwordauthentication|allowtcpforwarding|permittunnel|maxauthtries) '
```

Group the 16 mechanical findings into root causes (several lines are one problem).

**Task 3 — Design judgement.** Find what the linter cannot: evaluate each item in `design.yaml` against the 3.1
technical/business considerations and the 3.2 infrastructure considerations. Questions to guide you (not
answers): Where does restricted health data live, and is that allowed? What happens if VendorX ends the
contract? Which single device failure stops the clinic? Is every device in the right zone? What does each
failure mode do to patients and staff? What can the vendor reach, when, and how is it authenticated?

**Task 4 — Report.** Write a findings table: ID, area, severity (critical/high/medium/low), evidence (file and
line or command output), risk, fix. Rank the top five for the board and give a go/no-go recommendation with
conditions.

**Task 5 — Fix the package.** Copy `package/` to `package-v1/`, apply your fixes, and verify:

```bash
python3 scripts/review_lint.py package-v1        # target: 0 mechanical findings
sudo nft -c -f package-v1/fw01.nft
```

## 9. Verification

| # | Success criterion | Measure |
|---|---|---|
| 1 | At least 12 of the 15 findings in section 12 identified, including all four critical ones | Compare with the answer key after finishing |
| 2 | Each finding has evidence (file/line or command output) and a concrete fix | Report |
| 3 | `review_lint.py package-v1` reports 0 findings; `nft -c` passes | Commands |
| 4 | Board summary: top five risks and a conditional go/no-go in at most one page | Report |

## 10. Expected Output

Real output (Ubuntu 24.04, OpenSSH 9.6p1):

```text
$ python3 scripts/review_lint.py package
fw01.nft           chain input has policy accept
fw01.nft           SSH accepted from any source
fw01.nft           rule without destination/port: ip saddr 10.30.10.0/24 accept
fw01.nft           rule without destination/port: ip saddr 10.30.20.0/24 accept
fw01.nft           rule without destination/port: ip saddr 10.30.200.0/24 accept
fw01.nft           rule without destination/port: ip saddr 10.30.99.0/24 accept
sshd-bastion.conf  PermitRootLogin yes
sshd-bastion.conf  PasswordAuthentication yes
sshd-bastion.conf  AllowTcpForwarding yes
sshd-bastion.conf  PermitTunnel yes
sshd-bastion.conf  MaxAuthTries 10
wg0-fw01.conf      peer 'imaging vendor - permanent' AllowedIPs 10.30.200.50/32, 10.30.0.0/16
accounts.csv       clinicadmin: password never expires
accounts.csv       clinicadmin: shared account
accounts.csv       svc-pacs: password never expires
accounts.csv       vendor-img: password never expires

16 mechanical finding(s) - now review the design itself

$ sudo sshd -T -f <(...) | grep -E '^(permitrootlogin|passwordauthentication|allowtcpforwarding|permittunnel|maxauthtries) '
maxauthtries 10
permitrootlogin yes
passwordauthentication yes
allowtcpforwarding yes
permittunnel yes
```

## 11. Troubleshooting Scenarios

| # | Problem while reviewing | Approach |
|---|---|---|
| T1 | "The linter passes, so the design is fine" | The linter checks syntax patterns only; most critical findings in this package are design decisions |
| T2 | `sshd -T` complains about missing host keys | Pass a `HostKey` line (as in Task 2) or run on a host with openssh-server installed |
| T3 | Disagreement about a failure mode | Decide from the CIA priority *and* life safety; document the decision and the compensating control |
| T4 | Too many findings to present | Group by root cause, rank by impact × likelihood, show the top five |

## 12. Final Solution

Answer key (15 findings):

| ID | Area | Sev. | Evidence | Finding | Fix |
|---|---|---|---|---|---|
| A1 | Business (3.1.c) | Critical | design.yaml `ehr-saas region: us-east` vs `data_residency` | Restricted health data stored outside allowed regions (data sovereignty) | EU region contract or another provider; DPA with location clause |
| A2 | Technical (3.1.b) | Medium | `proprietary: true, exit_plan: none` | Vendor lock-in without exit plan or data export | Contractual export format, tested exit plan, escrow |
| A3 | Availability (3.1.b) | High | `fw01 ha: false, power: [psu1]`; `sw-core ha: false` | Single points of failure: one firewall with one PSU, one core switch | HA pair, redundant PSUs on separate circuits, second core or stacked switch |
| A4 | Zones (3.2.a) | Critical | fw01.nft `ip saddr 10.30.20.0/24 accept` | Unpatchable medical devices can reach any destination (OT exposure, lateral movement) | Allow only vendor update hosts/ports; deny medical → users/servers except required flows |
| A5 | Attack surface (3.2.a, 3.2.e) | Critical | input `policy accept`, `tcp dport 22 accept` | Firewall admin SSH from the Internet; fail-open input chain | Input `policy drop`; SSH only from mgmt |
| A6 | Zones (3.2.a) | High | users, VPN, mgmt rules without destination | Users and VPN can reach every zone including medical and mgmt | Explicit destination/port per flow; mgmt only from bastion |
| A7 | Placement (3.2.a) | High | design.yaml `bastion zone: users` | Bastion in the user zone: a compromised PC sits next to the admin jump host | Place bastion in mgmt; reachable only via VPN admins with MFA |
| A8 | Secure access (3.2.c) | High | sshd: root login, passwords, forwarding, tunnel, MaxAuthTries 10 | Bastion invites brute force and pivoting | `PermitRootLogin no`, keys/certificates + MFA, `AllowTcpForwarding no` (except ProxyJump via a dedicated user), `MaxAuthTries 3` |
| A9 | Secure access (3.2.c) | Critical | wg0 vendor `AllowedIPs ... 10.30.0.0/16`; design `vendor_access: permanent, no MFA, any internal destination` | Vendor peer may source the whole internal range, permanent unauthenticated access everywhere | Vendor `/32`, MFA, just-in-time enablement, only the imaging modality, session recording |
| A10 | Remote access (3.2.c) | Medium | `wireguard full tunnel for staff and the imaging vendor` | Vendor full tunnel routes its Internet traffic through the clinic | Split tunnel for vendor (single destination) |
| A11 | Identity (3.2.d) | High | accounts.csv `clinicadmin` shared, Domain Admins | No accountability; one leaked password = domain compromise | Named admin accounts, Protected Users, PAM/JIT |
| A12 | Identity (3.2.d) | High | `svc-pacs` in Domain Admins, never expires | Over-privileged static service account (Kerberoasting target) | gMSA, only PACS-Service rights |
| A13 | Identity (3.2.d) | Medium | `vendor-img` never expires, permanent | Standing vendor privilege; privilege creep | Expiry date, enable per maintenance window, periodic review |
| A14 | Failure modes (3.2.e) | High | `ips01 failure_mode: fail-closed` inline before medical devices | IPS failure cuts clinical systems off — patient-safety and availability impact | Fail-open (bypass) with alerting, or a passive sensor for this zone; compensating segmentation |
| A15 | Failure modes (3.2.e) | Critical (safety) | `door-fire-exit failure_mode: fail-secure` | Fire exit stays locked on power loss — life-safety violation | Fail-safe (unlock) on power loss/fire alarm; compensate with CCTV and alarm on opening |

The bastion's ProxyJump use needs TCP forwarding for the jump user only; disable it globally and enable it in a
`Match User` block. Minimal corrected firewall for `package-v1/fw01.nft` (passes `nft -c`):

```text
# package-v1/fw01.nft (sketch; interface names and host addresses are examples)
table inet fw01 {
    chain input {
        type filter hook input priority filter; policy drop;
        ct state established,related accept
        iifname "lo" accept
        ip saddr 10.30.99.0/24 tcp dport 22 accept comment "admin SSH from mgmt only"
        udp dport 51820 accept comment "WireGuard"
    }
    chain forward {
        type filter hook forward priority filter; policy drop;
        ct state established,related accept
        ip saddr 10.30.10.0/24 oifname "o-out" tcp dport { 80, 443 } accept comment "users -> Internet web"
        ip saddr 10.30.10.0/24 ip daddr 10.30.100.10 tcp dport 445 accept comment "users -> fs01"
        ip saddr 10.30.20.0/24 ip daddr 198.51.100.40 tcp dport 443 accept comment "medical -> vendor update host"
        ip saddr 10.30.200.50 ip daddr 10.30.20.30 tcp dport 443 accept comment "vendor -> imaging modality only"
        ip saddr 10.30.99.5 accept comment "bastion -> management targets"
    }
}
```

## 13. Lessons Learned

- Linters find syntax-level problems; the most dangerous findings are design decisions (sovereignty, safety,
  placement, standing vendor access).
- Failure modes must consider people first: fire exits fail safe, clinical paths rarely fail closed.
- Vendor remote access is a privileged path: least privilege, MFA, time-bound, recorded.
- Group findings by root cause and present the top risks — a 40-line list does not get fixed.

## 14. Cleanup and Reset

```bash
rm -rf package-v1
```

The original `package/` is never modified; re-run the lab from a fresh copy if you edited it.
