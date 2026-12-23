# Lab 10-02 — Assurance Fundamentals: Health Scores, Device Readiness and CLI Confirmation

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-10-02-assurance-health-scores` |
| Track / Module | CCNP ENARSI — [10 Advanced Troubleshooting](../../README.md) |
| Level | Fundamentals (lab.yaml `level`) |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | CML, GNS3, EVE-NG (IOSv 15.9(3)M, Ubuntu) |
| Requirements | 2 × IOSv, 1 × Ubuntu (free); 3 nodes, fits CML-Free. No Catalyst Center appliance required — controller data is representative JSON |
| Exam mapping | ENARSI 300-410 v1.1 — 4.7; ENCOR 350-401 v1.2 — 4.5 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, script checked with ruff; not executed against an appliance |

**Scope:** Exam — ENARSI 300-410 v1.1 (4.7 DNA Center / Catalyst Center Assurance)

## 1. Objective

- Interpret network health, device health (per KPI), client health and open issues as Assurance presents them.
- Recompute each score by hand from the KPI sub-scores and identify the KPI that sets it.
- Tell a monitoring gap (no health / unreachable) from a degraded device.
- Map every degraded KPI to the IOS CLI command that confirms it.
- Prepare IOS devices for assurance collection (SNMPv3, traps, syslog, NTP, SSH credentials, NetFlow) and verify each
  data source from the collector side.

## 2. Scenario

A Catalyst Center appliance will be installed next month. Until then the NOC receives a daily JSON export from a
sister company's appliance to train on, and must make the two lab routers "assurance-ready" so that they are
discovered with full health on day one. You get both tasks.

## 3. Required Devices

| Device | Role | Image / software | Qty |
|---|---|---|---|
| R1 | HQ router, management gateway | IOSv 15.9(3)M (CML-Free: IOL) | 1 |
| R2 | Branch router | IOSv 15.9(3)M | 1 |
| CC | Linux stand-in for the appliance (collector side) | Ubuntu 22.04/24.04 (free) | 1 |

On CC: `sudo apt install python3 snmp rsyslog nfdump chrony`, copy this lab's `data/` and `scripts/` folders.
Catalyst Center itself runs only on Cisco appliances or its virtual appliance and manages IOS XE devices (Catalyst
9000, ISR 4000, Catalyst 8000); IOSv is used here to practise the device-side configuration and CLI confirmation.

## 4. Topology

```mermaid
flowchart LR
    CC["CC (Ubuntu)<br/>10.0.99.20<br/>SNMP manager, syslog,<br/>NetFlow, NTP"] -- "eth0 — Gi0/1<br/>10.0.99.0/24" --- R1["R1 (HQ)<br/>Lo0 10.0.0.1"]
    R1 -- "Gi0/0 10.255.12.0/30 Gi0/0<br/>OSPF area 0" --- R2["R2 (Branch-1)<br/>Lo0 10.1.0.1<br/>Lo10 10.1.10.1/24"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Notes |
|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | Source of SSH, syslog, traps, NetFlow, NTP |
| R1 | Gi0/0 | 10.255.12.1/30 | FNF input |
| R1 | Gi0/1 | 10.0.99.1/24 | Management segment |
| R2 | Lo0 | 10.1.0.1/32 | Telemetry source |
| R2 | Lo10 | 10.1.10.1/24 | Branch LAN stand-in |
| R2 | Gi0/0 | 10.255.12.2/30 | FNF input |
| CC | eth0 | 10.0.99.20/24, gateway 10.0.99.1 | Collector |

| Data source | Device side | Appliance side |
|---|---|---|
| Inventory, KPIs | SNMPv3 authPriv user `ccsnmp`, group CC-GRP, ACL-CC-SNMP | UDP 161 polling |
| Events | Traps to 10.0.99.20, syslog informational | UDP 162 / UDP 514 |
| CLI / configuration | Local user `ccadmin` privilege 15, SSH v2 | TCP 22 |
| Flows (application health) | Flexible NetFlow FM-ASSURANCE | UDP 2055 in this lab (use the port your appliance release documents) |
| Time | `ntp server 10.0.99.20` | NTP |

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| Device | Final configuration |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |

| Data / script | Purpose |
|---|---|
| [data/network-health.json](data/network-health.json) | Overall and per-category network health |
| [data/device-health.json](data/device-health.json) | Device KPIs and overall health |
| [data/client-health.json](data/client-health.json) | Per-client onboarding and connectivity scores |
| [data/issues.json](data/issues.json) | Open issues |
| [scripts/health_report.py](scripts/health_report.py) | Recomputes scores, names the driving KPI and the CLI to run |

All JSON is representative data written for this lab, not a capture of a real appliance. Metadata: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Read the scores by hand (no script yet).** Open `data/device-health.json`. For every device write down
the lowest KPI, the resulting score and band (8–10 Good, 4–7 Fair, 1–3 Poor, no data = no health). Then:

1. Compute network health = Good devices ÷ devices with a score. Does BR2-R1 count in the denominator?
2. Compute the *Router* category score and compare it with `healthDistribution` in `data/network-health.json`.
3. Compute client health per site from `data/client-health.json` (onboarding score; once onboarded, the lower of
   onboarding and connectivity).
4. Sort `data/issues.json` by priority and decide which issue is a *monitoring* problem rather than a network fault.

**Task 2 — Check yourself with the script.**

```bash
cd scripts
python3 health_report.py ../data
python3 health_report.py ../data --json | python3 -m json.tool | head -40
```

Compare every number with your Task 1 notes. Explain why HQ-WLC1 has overall health 3 although its CPU is 9.

**Task 3 — Map KPIs to the CLI.** For R2 (interface link errors 6), HQ-ACC2 (CPU 2) and HQ-WLC1 (memory 3) write the
first two CLI commands you would run. Then run the R2 commands on your IOSv R2:

```text
R2# show interfaces GigabitEthernet0/0 | include errors|CRC|drops
R2# show interfaces counters errors
```

Your emulated link has no errors — record what non-zero values would have produced the KPI in the export and which
physical causes (duplex mismatch, cabling, optics) you would check next.

**Task 4 — Build the network.** Address CC (10.0.99.20/24, gateway 10.0.99.1). Configure R1 and R2 from
`configs/final/` (enter the configuration manually to practise it), generate the SSH keys, and create the SNMPv3 user,
which is not stored in the running configuration:

```text
R1(config)# snmp-server user ccsnmp CC-GRP v3 auth sha CHANGE_ME_LAB_ONLY priv aes 128 CHANGE_ME_LAB_ONLY
```

Replace the placeholders with your own lab-only values. Repeat on R2. On CC enable UDP syslog reception
(`module(load="imudp")` and `input(type="imudp" port="514")` in `/etc/rsyslog.d/10-remote.conf`), start
`nfcapd -D -w /var/cache/nfdump -p 2055` and allow NTP clients in chrony (`allow 10.0.0.0/8`, `local stratum 8`).

**Task 5 — Prove each data source from the collector side (this is what discovery and Assurance need).**

```bash
snmpget -v3 -l authPriv -u ccsnmp -a SHA -A CHANGE_ME_LAB_ONLY -x AES -X CHANGE_ME_LAB_ONLY 10.0.0.1 SNMPv2-MIB::sysName.0
snmpwalk -v3 -l authPriv -u ccsnmp -a SHA -A CHANGE_ME_LAB_ONLY -x AES -X CHANGE_ME_LAB_ONLY 10.1.0.1 1.3.6.1.4.1.9.9.109.1.1.1.1.8
snmpwalk -v3 -l authPriv -u ccsnmp -a SHA -A CHANGE_ME_LAB_ONLY -x AES -X CHANGE_ME_LAB_ONLY 10.1.0.1 IF-MIB::ifInErrors
ssh ccadmin@10.1.0.1 'show version | include uptime'
sudo tail -n 20 /var/log/syslog | grep -E '10\.0\.0\.1|10\.1\.0\.1'
nfdump -R /var/cache/nfdump -c 10
chronyc clients
```

The CPU OID (cpmCPUTotal5minRev) and `ifInErrors` are examples of the counters behind the CPU and interface
KPIs. On the routers confirm `show snmp user`, `show ntp associations`, `show flow exporter FE-CC statistics`.

**Task 6 — Simulate a monitoring gap.** On R2 change `ACL-CC-SNMP` to permit 10.0.99.21 only and repeat the
snmpget. Explain how this would appear in Assurance (device unreachable / no health, issue like BR2-R1's in the
export) although users at Branch-1 are unaffected. Restore the ACL.

## 9. Verification

| Command | Device | Expected result / what it proves |
|---|---|---|
| `python3 health_report.py ../data` | CC | Network health 57 % computed = reported; R2 driver interfaceLinkErrHealth; BR2-R1 no health |
| `snmpget -v3 ... sysName.0` | CC → R1, R2 | `STRING: R1.lab.example.com` / `R2.lab.example.com` |
| `show snmp user` | R1, R2 | `ccsnmp`, group CC-GRP, SHA / AES128 |
| `show snmp group` | R1, R2 | CC-GRP v3 priv, access list ACL-CC-SNMP |
| `show ntp associations` | R1, R2 | `*~10.0.99.20` |
| `ssh ccadmin@10.1.0.1` | CC | Login at privilege 15 |
| `show flow exporter FE-CC statistics` | R1, R2 | Packets sent increasing |
| `nfdump -R /var/cache/nfdump` | CC | Flows from exporters 10.0.0.1 and 10.1.0.1 |
| `tail /var/log/syslog` | CC | Router messages with real timestamps |

## 10. Expected Output

```text
$ python3 health_report.py ../data
Device     Site                   Score Band       Driver KPI                   Confirm on the CLI
R1         Global/Lab/HQ              9 Good       -
R2         Global/Lab/Branch-1        6 Fair       interfaceLinkErrHealth       show interfaces counters errors ; ...
BR2-R1     Global/Lab/Branch-2        - No health  reachability                 From the appliance: ping, SNMP and SSH ...
HQ-ACC2    Global/Lab/HQ              2 Poor       cpuHealth                    show processes cpu sorted 5sec | exclude 0.00%
HQ-WLC1    Global/Lab/HQ              3 Poor       memoryHealth                 show processes memory sorted ; ...

Network health: computed 57% (4/7 Good, 1 without health) - reported 57%
Client health by site: Global/Lab/HQ 50%, Global/Lab/Branch-1 50%
Open issues (by priority):
  P1 BR2-R1: Network device BR2-R1 is unreachable from Catalyst Center
```

(Abbreviated: Good devices HQ-CORE1, HQ-ACC1 and B1-ACC1 omitted.)

```text
R2# show snmp group
groupname: CC-GRP                           security model:v3 priv
contextname: <no context specified>         storage-type: nonvolatile
readview : v1default                        writeview: <no writeview specified>
notifyview: <no notifyview specified>
row status: active      access-list: ACL-CC-SNMP
```

## 11. Troubleshooting Scenarios

| Symptom | Likely cause | How to confirm | Fix |
|---|---|---|---|
| Device discovered but "No health" | SNMP blocked by ACL or wrong v3 credentials | `snmpget` from collector times out; ACL deny counter | Correct ACL / credentials |
| Health score stale after a fix | Collection interval not yet elapsed | Compare device CLI (fixed) with score timestamp | Wait; verify on CLI first |
| Application health empty | No flow export or wrong collector port | `show flow exporter ... statistics`, tcpdump on collector | Exporter destination/port, monitor on interface |
| Events missing in timeline | Syslog level too high, no traps | `show logging`, `show snmp host` | `logging trap informational`, enable traps |
| Timestamps disagree | No NTP | `show ntp associations` | NTP to the appliance or a common source |
| Script: `KeyError` | Export from a different release with other field names | Inspect the JSON | Adapt the field names in `health_report.py` |

## 12. Final Solution

Both routers are discoverable and fully monitored: SNMPv3 authPriv restricted to 10.0.99.20, traps and informational
syslog sourced from Loopback0, NTP from the appliance, an SSH account for CLI collection, and Flexible NetFlow export.
The health analysis shows network health 57 % driven by a Fair branch router (interface errors), a Poor access
switch (CPU), a Poor wireless controller (memory) and one monitoring gap (BR2-R1 unreachable).
Final configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg).

## 13. Lessons Learned

- Device health is the minimum KPI: always read *which* KPI, not just the number.
- Network health counts only devices with a score; unreachable devices are a separate monitoring problem.
- A health score is a pointer to the CLI, not a diagnosis.
- Assurance depends on basic management-plane services; an SNMP ACL can make a healthy router look dead.

> **ملاحظة:** درجة صحة الجهاز هي أدنى مؤشر KPI لديه؛ اقرأ المؤشر المسبب ثم أكّد على سطر الأوامر قبل أي تغيير.

## 14. Cleanup and Reset

On CC stop `nfcapd` (`sudo pkill nfcapd`), delete `/var/cache/nfdump/*` and remove `/etc/rsyslog.d/10-remote.conf` if
the VM is reused. On the routers remove the SNMPv3 user (`no snmp-server user ccsnmp CC-GRP v3`), then
`write erase` + `reload`, or stop, wipe and delete the CML lab (GNS3/EVE-NG: delete the project). The JSON files are
read-only fixtures — nothing to reset.
