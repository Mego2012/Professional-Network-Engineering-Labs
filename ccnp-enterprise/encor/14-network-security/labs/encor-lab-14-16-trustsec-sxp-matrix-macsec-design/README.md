# Lab 14-16 — TrustSec with SXP, a Default-Deny SGT Matrix as Code, and MACsec Placement: Design and Multi-Fault Troubleshooting

**Scope:** Exam — ENCOR 350-401 v1.2

| Item | Value |
|---|---|
| Lab ID | `encor-lab-14-16-trustsec-sxp-matrix-macsec-design` |
| Track / Module | CCNP ENCOR — [14 Network Security](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 240 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Catalyst 8000V 17.x for R1/R2 (CML reference image; SXP/SGACL support depends on release); Ubuntu EMP, SRV-WEB, SRV-DB with wpasupplicant and the `macsec` module (free); Python 3.10+ with PyYAML. 5 nodes — fits CML-Free. Complete Labs 14-14 and 14-15 first |
| Exam mapping | ENCOR 350-401 v1.2 — 5.4.d TrustSec and MACsec |
| Validation status | Static review — configs checked by `tools/lint_configs.py`; `sgt_matrix.py` lint-checked and run against the policy file and R2.cfg only; nothing was run on an emulator |

## 1. Objective

- Propagate IP-to-SGT bindings with SXP where inline tagging is not possible, and verify speaker/listener state.
- Design a default-deny SGT matrix including stateless return traffic, and keep it as code.
- Validate the matrix with a script, render the IOS XE configuration and detect drift on the device.
- Place MACsec in a design (host links, switch uplinks, server links, WAN) and build an MKA-protected server-to-server link.
- Diagnose five simultaneous faults across SXP, classification, the matrix and MKA.

## 2. Scenario

The pilot of Lab 14-15 is approved. Production has two constraints: the access layer contains switches that cannot
insert SGTs in hardware, so bindings travel over **SXP**; and the security team wants **default-deny** between groups
with every allowed flow documented in version control. A separate replication link between the web and database
servers crosses a shared patch room and must be encrypted with **MACsec**.

| SGT | Group | Members |
|---|---|---|
| 10 | Employees | 10.0.10.0/24 |
| 20 | Contractors | 10.0.10.20/32 (host binding overrides the /24) |
| 30 | Web_Servers | 10.0.30.10 |
| 40 | DB_Servers | 10.0.31.20 |

## 3. Required Devices

| Device | Role | Suggested image | Qty |
|---|---|---|---|
| R1 | Classification, SXP speaker | Catalyst 8000V 17.x | 1 |
| R2 | SXP listener, enforcement | Catalyst 8000V 17.x | 1 |
| EMP | Employee host + contractor alias address | Ubuntu 22.04/24.04 (free) | 1 |
| SRV-WEB | Web server, MACsec peer | Ubuntu 22.04/24.04 with nginx, wpasupplicant (free) | 1 |
| SRV-DB | Database server, MACsec peer | Ubuntu 22.04/24.04 with a TCP 5432 listener, wpasupplicant (free) | 1 |

## 4. Topology

```mermaid
flowchart LR
    EMP["EMP 10.0.10.10 (SGT 10)<br/>alias 10.0.10.20 (SGT 20)"] -- "Gi2" --- R1["R1<br/>sgt-map + SXP speaker"]
    R1 -- "Gi1 10.255.0.1 — SXP TCP 64999 — 10.255.0.2 Gi1" --- R2["R2<br/>SXP listener<br/>default-deny matrix"]
    R2 -- "Gi2" --- WEB["SRV-WEB 10.0.30.10 (SGT 30)"]
    R2 -- "Gi3" --- DB["SRV-DB 10.0.31.20 (SGT 40)"]
    WEB -- "eth1 10.0.40.1 — MACsec MKA — eth1 10.0.40.2" --- DB
```

## 5. IP Addressing Table

| Device | Interface | IPv4 |
|---|---|---|
| R1 | Gi1 / Gi2 / Lo0 | 10.255.0.1/30, 10.0.10.1/24, 10.255.255.1/32 |
| R2 | Gi1 / Gi2 / Gi3 / Lo0 | 10.255.0.2/30, 10.0.30.1/24, 10.0.31.1/24, 10.255.255.2/32 |
| EMP | eth0 | 10.0.10.10/24 + 10.0.10.20/24 (secondary), gw 10.0.10.1 |
| SRV-WEB | eth0 / MACsec on eth1 | 10.0.30.10/24 gw 10.0.30.1; 10.0.40.1/30 |
| SRV-DB | eth0 / MACsec on eth1 | 10.0.31.20/24 gw 10.0.31.1; 10.0.40.2/30 |

## 6. VLAN Table

Not applicable — routed interfaces and a point-to-point server link.

## 7. Configuration Files

| Item | File |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 (matrix block generated) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| Matrix source of truth | [policy/sgt-matrix.yaml](policy/sgt-matrix.yaml) |
| Matrix checker/renderer | [scripts/sgt_matrix.py](scripts/sgt_matrix.py) |
| MKA file (SRV-WEB; SRV-DB with `mka_priority=20`) | [configs/final/SRV-WEB/wpa_supplicant-mka.conf](configs/final/SRV-WEB/wpa_supplicant-mka.conf) |

## 8. Implementation Steps

**Task 1 — Baseline.** Addressing and OSPF only. On EMP add the alias: `sudo ip addr add 10.0.10.20/24 dev eth0`.
On SRV-DB start a listener: `nc -lk 5432`. All flows work (EMP → web, EMP → DB, web → DB).

**Task 2 — Classification with overlapping bindings.** Configure the two `cts role-based sgt-map` lines on R1 and the
two server bindings on R2. On R1, `show cts role-based sgt-map all` lists 10.0.10.0/24 → 10 and 10.0.10.20 → 20.
Explain which SGT a packet from 10.0.10.20 gets (longest match).

**Task 3 — SXP.** Configure R1 as speaker and R2 as listener with the shared password and source addresses.

```text
R1# show cts sxp connections brief
R2# show cts sxp connections brief
R2# show cts sxp sgt-map brief
R2# show cts role-based sgt-map all        ! the user bindings now appear with source SXP
```

Capture the SXP session (TCP 64999, MD5 TCP option) on the R1–R2 link. Compare with Lab 14-15: what does SXP carry
(bindings, control plane) versus inline tagging (the tag in every frame, data plane)? Why is the enforcement point
still R2?

**Task 4 — Design the matrix.** Before touching R2, edit [sgt-matrix.yaml](policy/sgt-matrix.yaml) for the policy
below and run the checker until it reports no errors:

| Flow | Allowed |
|---|---|
| Employees → Web | TCP 80, 443, ICMP |
| Contractors → Web | TCP 443 |
| Web → DB | TCP 5432 |
| Employees/Contractors → DB | nothing |
| Everything else | nothing (default `DENY-IP`) |

```bash
pip install pyyaml        # if needed
python3 scripts/sgt_matrix.py policy/sgt-matrix.yaml
```

Deliberately remove the `30: {20: WEB-REPLIES}` cell and run it again: error **E4** explains that contractors' HTTPS
replies (source port 443, from SGT 30 to SGT 20) would hit the default deny. Put an address into an RBACL entry and
see **E3**. Restore the file.

**Task 5 — Deploy and check for drift.** Paste the rendered lines into R2, then `cts role-based enforcement`. Save the
running config to your workstation (`show running-config | redirect` or copy/paste) and run:

```bash
python3 scripts/sgt_matrix.py policy/sgt-matrix.yaml --check-config R2-running.cfg
```

`config check: 0 missing line(s)` is the acceptance criterion. Then test:

| From | Test | Expected |
|---|---|---|
| EMP (10.0.10.10) | `curl -s http://10.0.30.10`, `curl -sk https://10.0.30.10`, `ping 10.0.30.10` | allowed |
| EMP (10.0.10.10) | `nc -zv -w3 10.0.31.20 5432` | denied (default) |
| EMP as contractor | `curl -sk --interface 10.0.10.20 https://10.0.30.10` | allowed |
| EMP as contractor | `curl -s -m5 --interface 10.0.10.20 http://10.0.30.10` | denied |
| SRV-WEB | `nc -zv -w3 10.0.31.20 5432` | allowed |
| SRV-WEB | `ping -c2 10.0.31.20` | denied |

`show cts role-based counters` shows each cell, including `*`/default denies.

**Task 6 — MACsec on the replication link.** On SRV-WEB and SRV-DB generate one CAK and CKN, install the MKA file
(mode 0600, SRV-DB with `mka_priority=20`), start `wpa_supplicant -B -i eth1 -D macsec_linux -c ...`, address the new
macsec interfaces (10.0.40.1/30, .2/30) and test with `nc` on 5432 across 10.0.40.0/30. Verify with
`ip macsec show`, a capture on the link (EAPoL-MKA, then 0x88E5 only) and `wpa_cli -i eth1 status`.

Note that this link bypasses R2: the SGACL matrix does **not** apply to it. Decide whether that is acceptable for a
replication link and document the compensating control (host firewall on both servers).

**Task 7 — Placement design (deliverable).** Write one page that answers, for the campus in this scenario:

1. Which links get MACsec, and with which key management: user access ports (802.1X + MKA with keys from the EAP session, `should-secure` during migration), access–distribution uplinks (MKA PSK `macsec network-link`), server links (MKA PSK), WAN (MACsec only over Layer 2 services that pass 802.1AE; otherwise IPsec).
2. Where SGTs are assigned (ISE at 802.1X/MAB, static for servers), how they propagate (inline where hardware supports it — protected by MACsec so the tag cannot be forged — SXP elsewhere), and where they are enforced (egress, close to the destination).
3. MTU impact of MACsec and of the CMD header on every link in the path.
4. How the matrix is changed: pull request on `sgt-matrix.yaml` → checker in CI → render → drift check.

Reference configuration for a MACsec-capable Catalyst 9000 uplink (not loaded in this lab, for the design document only):

```text
key chain MKA-UPLINK macsec
 key 01
  cryptographic-algorithm aes-128-cmac
  key-string CHANGE_ME_LAB_ONLY
mka policy MKA-UPLINK-POL
 macsec-cipher-suite gcm-aes-128
interface TenGigabitEthernet1/1/1
 macsec network-link
 mka policy MKA-UPLINK-POL
 mka pre-shared-key key-chain MKA-UPLINK
```

**Task 8 — Multi-fault troubleshooting.** A partner applies all faults from section 11 at once. Work in the order
classification → propagation → policy → enforcement → link security, and log symptom, evidence and fix for each.

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `show cts sxp connections brief` | R1, R2 | Peer, mode, status On, duration |
| `show cts sxp sgt-map brief` | R2 | Bindings learned from the speaker |
| `show cts role-based sgt-map all` | R1, R2 | Active bindings and sources (CLI/SXP) |
| `show cts role-based permissions` | R2 | Default and per-cell RBACLs |
| `show cts role-based counters` | R2 | Permitted/denied per cell |
| `sgt_matrix.py ... --check-config` | Workstation | Matrix valid, device matches source of truth |
| `ip macsec show`, `wpa_cli -i eth1 status` | SRV-WEB/DB | MKA live, SAK installed |

## 10. Expected Output

Representative output:

```text
R2# show cts sxp connections brief
 SXP              : Enabled
 Highest Version Supported: 4
 Default Password : Set
 Default Source IP: 10.255.0.2
Connection retry open period: 120 secs
Reconcile period: 120 secs
Retry open timer is not running
Peer-Sequence traverse limit for export: Not Set
Peer-Sequence traverse limit for import: Not Set
----------------------------------------------------------------------------------------------------------------------------------
Peer_IP          Source_IP        Conn Status                                          Duration
----------------------------------------------------------------------------------------------------------------------------------
10.255.0.1       10.255.0.2       On                                                   0:00:12:41 (dd:hr:mm:sec)

Total num of SXP Connections = 1
```

```text
R2# show cts role-based sgt-map all
Active IPv4-SGT Bindings Information

IP Address              SGT     Source
============================================
10.0.10.0/24            10      SXP
10.0.10.20              20      SXP
10.0.30.10              30      CLI
10.0.31.20              40      CLI
```

```text
$ python3 scripts/sgt_matrix.py policy/sgt-matrix.yaml --check-config configs/final/R2.cfg
config check: 0 missing line(s)
result: 0 error(s), 0 warning(s)
```

## 11. Troubleshooting Scenarios

**Fault 1 — SXP stays "Pending On" / "Off"**

- *Break it:* on R2 change the SXP connection to `mode local speaker` (both sides speakers).
- *Evidence:* `show cts sxp connections` — both ends speaker; R2 has no SXP bindings, user traffic hits the default deny.
- *Fix:* one speaker, one listener (or `both` with SXPv4 bidirectional).

**Fault 2 — SXP TCP session resets**

- *Break it:* change `cts sxp default password` on R1 only.
- *Evidence:* `debug cts sxp error`/log messages about MD5; capture shows TCP RST on 64999.
- *Fix:* same password on both peers (stored in a vault, not in Git).

**Fault 3 — Contractor gets employee rights**

- *Break it:* on R1 replace `cts role-based sgt-map 10.0.10.20 sgt 20` with `cts role-based sgt-map 10.0.10.16/28 sgt 10`.
- *Evidence:* R2 binding table shows 10.0.10.20 covered only by SGT 10 prefixes; HTTP from the alias works.
- *Fix:* restore the host binding; review binding overlaps as part of the change.

**Fault 4 — HTTPS from contractors times out, HTTP from employees works**

- *Break it:* remove `cts role-based permissions from 30 to 20 WEB-REPLIES` on R2.
- *Evidence:* counters show denies in cell 30→20; `sgt_matrix.py --check-config` reports drift.
- *Fix:* re-render from the YAML; never hand-edit the matrix on the device.

**Fault 5 — Replication link silently down**

- *Break it:* on SRV-DB change `mka_ckn`.
- *Evidence:* `wpa_supplicant` log: MKPDUs ignored, no live peer; `ip macsec show` without an installed SA.
- *Fix:* identical CKN/CAK; monitor MKA state, because MACsec fails closed.

## 12. Final Solution

R1 classifies users and advertises the bindings to R2 over SXP. R2 enforces a default-deny matrix generated from
`policy/sgt-matrix.yaml`, including explicit return-traffic cells; the checker reports no errors and no drift. The
web–database replication link is encrypted with MACsec (MKA PSK). The placement design documents MACsec, SGT
assignment, propagation and enforcement for the campus. Files: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) ·
[sgt-matrix.yaml](policy/sgt-matrix.yaml) · [sgt_matrix.py](scripts/sgt_matrix.py) · [MKA](configs/final/SRV-WEB/wpa_supplicant-mka.conf).

## 13. Lessons Learned

- SXP decouples propagation from hardware: bindings move in the control plane and the tag is inserted (or looked up) where the hardware can.
- Default-deny matrices need explicit, reviewed return-traffic cells because SGACLs are stateless.
- Treating the matrix as code — validate, render, detect drift — prevents the "hand-edited cell" class of outage.
- MACsec placement is a design decision per link type; traffic on a MACsec link that bypasses the enforcement point is outside the SGACL policy and needs its own control.

> **ملاحظة:** بروتوكول SXP ينقل ربط العناوين بالمجموعات (IP-SGT) بين الأجهزة عندما لا يدعم العتاد إضافة الوسم داخل الإطار.

## 14. Cleanup and Reset

1. SRV-WEB/SRV-DB: stop wpa_supplicant, delete the macsec interfaces and `/etc/wpa_supplicant/mka-eth1.conf`, stop the 5432 listener.
2. EMP: `sudo ip addr del 10.0.10.20/24 dev eth0`.
3. Workstation: delete saved running-configs (`R2-running.cfg`) that contain the SXP password line.
4. R1/R2: `write erase` + `reload` without saving. GNS3: delete or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-16-trustsec-sxp-matrix-macsec-design --replace`. CML: Stop → Wipe → Delete.
