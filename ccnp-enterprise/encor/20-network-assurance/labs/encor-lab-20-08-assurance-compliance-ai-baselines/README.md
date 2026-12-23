# Lab 20-08 — Catalyst Center at Scale: Assurance Intent, Compliance and AI Baselines

**Scope:** Exam — ENCOR 350-401 v1.2 (4.5 Catalyst Center for configuration, monitoring and management using traditional and AI-powered workflows)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-20-08-assurance-compliance-ai-baselines` |
| Track / Module | CCNP ENCOR — [20 Network Assurance](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Cat8000v 17.9+, Cat9kv 17.12 (IOSvL2 fallback with known gaps), Ubuntu with Python 3.10+, one Linux container (4 nodes); **no Catalyst Center appliance needed**. See lab.yaml `requirements` |
| Exam mapping | ENCOR 350-401 v1.2 — 4.5 |
| Validation status | Static review — configs checked by `tools/lint_configs.py`; scripts pass `ruff`, the offline `pytest` suite was executed and the audit of `configs/final` returns COMPLIANT; not executed on an emulator |

## 1. Objective

- Turn assurance requirements into a machine-checkable **intent** (design) and defend each acceptance criterion.
- Audit device running-configurations against that intent and generate remediation CLI — the compliance → remediation loop that Catalyst Center runs for configuration, image and network-settings compliance.
- Apply remediation to an IOS XE router and a Catalyst 9000 switch (including SISF device-tracking for wired client data) and prove compliance by re-auditing.
- Explain how AI-driven issues differ from threshold-based issues by building a per-hour baseline over two weeks of KPI data and comparing it with a static threshold.
- Produce an operations recommendation: which KPIs keep static thresholds, which move to baselines, and how to tune them.

## 2. Scenario

After the pilot (Labs 20-06 and 20-07) the company will onboard 120 sites. Two problems surfaced:
half the pilot devices were missing at least one telemetry setting, so health scores were wrong
for weeks; and the NOC is drowning in "slow wireless onboarding" alerts every morning while a real
night-time authentication problem at HQ went unnoticed. You own the assurance standard: write it,
enforce it, and recommend how alerting should work.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 (BR1-R1) | Branch router | Cat8000v 17.9+ | 1 |
| SW1 (BR1-SW1) | Access switch with SISF device-tracking | Cat9kv 17.12 (IOSvL2 fallback: device-tracking and NETCONF will be reported as findings you cannot fix) | 1 |
| PC1 | Wired client (to populate the device-tracking table) | Alpine/Ubuntu container | 1 |
| CC-STANDIN | Collector stand-in (NTP, syslog, traps, IPFIX) and analysis host with Python 3.10+, PyYAML, pytest | Ubuntu 22.04/24.04 | 1 |

## 4. Topology

```mermaid
flowchart LR
    R1["R1 = BR1-R1 Cat8000v<br/>Lo0 10.0.0.1<br/>Gi2.10 10.0.10.1 · Gi2.99 10.0.99.1"] -- "Gi2 — trunk 10,99 (native 999) — Gi1/0/24" --- SW1["SW1 = BR1-SW1 Cat9kv<br/>Vlan99 10.0.99.2<br/>device-tracking CC-IPDT"]
    SW1 -- "Gi1/0/1 VLAN 10" --- PC1["PC1 10.0.10.10"]
    SW1 -- "Gi1/0/23 VLAN 99" --- CC["CC-STANDIN 10.0.99.20<br/>NTP · syslog · traps · IPFIX 6007<br/>readiness_check.py · baseline.py"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Loopback0 | 10.0.0.1/32 | Management address, telemetry source |
| R1 | Gi2.10 | 10.0.10.1/24 | Users, IPFIX monitored |
| R1 | Gi2.99 | 10.0.99.1/24 | Management VLAN gateway |
| SW1 | Vlan99 | 10.0.99.2/24 | Management address, telemetry source (Layer 2 switch, no loopback) |
| PC1 | eth0 | 10.0.10.10/24, gw .1 | Wired client |
| CC-STANDIN | eth0 | 10.0.99.20/24, gw .1 | Collector stand-in (`ip route add 10.0.0.0/16 via 10.0.99.1`) |

## 6. VLAN Table

| VLAN | Name | Subnet | SW1 ports |
|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | Gi1/0/1, Gi1/0/2 (spare, shut), trunk Gi1/0/24 |
| 99 | MGMT | 10.0.99.0/24 | Gi1/0/23, trunk Gi1/0/24, SVI |
| 999 | NATIVE-UNUSED | — | trunk native |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [design/assurance-intent-draft.yaml](design/assurance-intent-draft.yaml) | Colleague's draft — fails all 7 criteria (deliverable 1: fix it) |
| [design/assurance-intent.yaml](design/assurance-intent.yaml) | Reference solution |
| [captures/](captures/BR1-R1.txt) | Sample running-config excerpts of BR1-R1, BR1-SW1, HQ-CSW1 (written for this lab) |
| [scripts/readiness_check.py](scripts/readiness_check.py) | `validate` the design, `audit` captures, write remediation |
| [data/hq-onboarding-hourly.csv](data/hq-onboarding-hourly.csv) | 15 days of hourly wireless onboarding time at HQ (synthetic, generated for this lab) |
| [scripts/baseline.py](scripts/baseline.py) | Static threshold vs learned per-hour baseline |
| [tests/test_lab_scripts.py](tests/test_lab_scripts.py) | Offline tests |
| [configs/final/R1.cfg](configs/final/R1.cfg), [configs/final/SW1.cfg](configs/final/SW1.cfg) | Compliant end state |

Start R1 and SW1 with addressing, VLANs, trunk, users and SSH only, and **deliberately** copy the
gaps from `captures/BR1-R1.txt` (logging trap warnings, no source interface, exporter on UDP 2055,
monitor not applied, no NETCONF) onto R1 so the audit has something to find.

## 8. Implementation Steps

**Task 1 — Fix the design (deliverable 1).**

```bash
cd scripts
python3 readiness_check.py validate ../design/assurance-intent-draft.yaml
```

Seven criteria fail (C1–C7). Correct the draft one criterion at a time, re-running `validate`
after each change, until it prints `design OK`. For each criterion write one sentence on the
assurance consequence of getting it wrong — for example, C4: messages sourced from an interface
address do not match the management IP Catalyst Center discovered, so events would not attach to
the device; C7: without device-tracking, wired clients have no IP-to-MAC-to-port data, so Client 360
and wired client health are empty. Compare your file with `assurance-intent.yaml`.

**Task 2 — Audit the sample estate.**

```bash
python3 readiness_check.py audit ../design/assurance-intent.yaml ../captures/*.txt --out remediation
cat remediation/*.txt
```

Explain each finding and check that each remediation line is correct IOS XE syntax. Note what the
tool cannot fix on its own (the `! apply on the user-facing interface` comment): a human or a
template must decide where the monitor goes. In Catalyst Center this is the compliance view
(running config vs intended) followed by provisioning a template or re-provisioning network settings.

**Task 3 — Collector stand-in.** On CC-STANDIN start chrony (allow 10.0.0.0/8), rsyslog with UDP
514, `snmptrapd -f -Lo` and `nfcapd -w ~/cc-flows -p 6007 -D` (as in Lab 20-06).

**Task 4 — Audit your own devices.** Capture the configurations and audit them:

```bash
ssh ccadmin@10.0.99.1 "show running-config" > ../captures/R1.txt
ssh ccadmin@10.0.99.2 "show running-config" > ../captures/SW1.txt
python3 readiness_check.py audit ../design/assurance-intent.yaml ../captures/R1.txt ../captures/SW1.txt --out remediation
```

The hostnames R1 and SW1 are resolved through the `aliases:` lists in the design. Record the
findings (expect the five R1 gaps you planted; SW1 depends on how much you configured).

**Task 5 — Remediate and re-audit.** Paste `remediation/BR1-R1-remediation.txt` into R1, then add the
two `ip flow monitor CC-MON input|output` lines on Gi2.10. On SW1 configure the device-tracking
policy and attach it to every access port:

```text
device-tracking policy CC-IPDT
 tracking enable
interface range GigabitEthernet1/0/1 - 2 , GigabitEthernet1/0/23
 device-tracking attach-policy CC-IPDT
```

Re-capture and re-audit until both devices print `COMPLIANT`. Then prove the data sources work:
`show device-tracking database` on SW1 lists PC1 (10.0.10.10, its MAC, Gi1/0/1) after PC1 pings its
gateway; `show flow exporter CC-EXP statistics` on R1 shows packets; tcpdump on CC-STANDIN shows
syslog from 10.0.0.1 and 10.0.99.2.

**Task 6 — Static threshold vs learned baseline.**

```bash
python3 baseline.py ../data/hq-onboarding-hourly.csv
python3 baseline.py ../data/hq-onboarding-hourly.csv --min-rise 0.3
python3 baseline.py ../data/hq-onboarding-hourly.csv --threshold 2000
```

Fill in this table (deliverable 2):

| Event | Static 3000 ms | Baseline (K=3, min-rise 0.2) | Real problem? |
|---|---|---|---|
| 08:00 peaks on 16, 18, 20, 21 Dec | ... | ... | Arrival peak, normal for this site |
| 22 Dec 03:00–04:00 (≈1600 ms vs ≈420 normal) | ... | ... | Yes — authentication server failover at night |
| 21 Dec 14:00 (1600 ms vs ≈900 normal) | ... | ... | Yes — short RADIUS timeout |
| 15 Dec 15:00 and 21 Dec 19:00 | ... | ... | Noise — what removes them? |

Then explain why lowering the static threshold to 2000 ms does not help (more morning alerts, the
night event is still below it), and how a per-site, per-hour model fixes both — the principle behind
AI-driven issues in Catalyst Center (AI Network Analytics learns baselines per site and KPI in the
cloud and raises issues marked AI-driven when the KPI leaves the predicted range).

**Task 7 — Recommendation (deliverable 3).** Half a page for the NOC manager: which KPIs keep fixed
thresholds (device unreachable, PoE failure, power supply — binary or safety-critical), which move to
baselines (onboarding time, DHCP/AAA latency, throughput — strongly time-of-day dependent), how
many days of learning are needed before trusting a baseline, how to tune K/min-rise against noise,
and how the compliance audit becomes a gate in the onboarding process for the 120 sites.

**Task 8 — Run the tests.** From the lab directory: `python3 -m pytest -q tests` — five tests pass.

## 9. Verification

| Command / check | What it proves |
|---|---|
| `readiness_check.py validate <your design>` → `design OK` | Design meets C1–C7 |
| `readiness_check.py audit ... captures/*.txt` | Sample estate findings and remediation files generated |
| `readiness_check.py audit ... R1.txt SW1.txt` → `COMPLIANT` ×2 | Your devices meet the intent after remediation |
| `show device-tracking database` (SW1) | Wired client binding PC1 IP/MAC/port — data for Client 360 |
| `show device-tracking policy CC-IPDT` (SW1) | Policy attached to the access ports |
| `show flow exporter CC-EXP statistics` (R1) | IPFIX to UDP 6007 |
| `show logging \| include Trap\|10.0.99.20` (R1, SW1) | Informational syslog to the collector |
| `baseline.py` output | Static alerts only at 08:00; baseline catches 21 Dec 14:00 and 22 Dec 03:00–04:00 |
| `python3 -m pytest -q tests` | 5 passed |

## 10. Expected Output

Produced by running the scripts against the bundled files:

```text
$ python3 readiness_check.py audit ../design/assurance-intent.yaml ../captures/*.txt
== BR1-R1: 5 finding(s)
   - syslog source is not Loopback0 (the address used at discovery)
   - logging trap warnings drops level-6 events
   - NETCONF disabled
   - flow exporter CC-EXP uses the wrong UDP port
   - flow monitor CC-MON is not applied to any interface
== BR1-SW1: 2 finding(s)
   - SNMPv1/v2c community present (snmp-server community ...)
   - GigabitEthernet1/0/2: access port without device-tracking (no wired client data)
== HQ-CSW1: COMPLIANT
```

```text
$ python3 baseline.py ../data/hq-onboarding-hourly.csv
samples evaluated (after 7 days of learning): 192

Static threshold > 3000 ms alerts: 4
  2026-12-16 08:00  value  3075 ms  baseline mean  2959  upper band  3385
  2026-12-18 08:00  value  3003 ms  baseline mean  2941  upper band  3207
  2026-12-20 08:00  value  3057 ms  baseline mean  2935  upper band  3181
  2026-12-21 08:00  value  3006 ms  baseline mean  2963  upper band  3219

Baseline anomalies (mean + 3 sd): 5
  2026-12-15 15:00  value  1082 ms  baseline mean   897  upper band   994
  2026-12-21 14:00  value  1600 ms  baseline mean   908  upper band  1164
  2026-12-21 19:00  value   762 ms  baseline mean   561  upper band   660
  2026-12-22 03:00  value  1650 ms  baseline mean   419  upper band   502
  2026-12-22 04:00  value  1580 ms  baseline mean   430  upper band   538
```

Representative device output:

```text
SW1# show device-tracking database
Binding Table has 2 entries, 1 dynamic (0 limit)
Codes: L - Local, S - Static, ND - IPv6 ND, ARP - IPv4 ARP, DH4 - IPv4 DHCP, DH6 - IPv6 DHCP, PKT - Other Packet, API - API created
    Network Layer Address    Link Layer Address  Interface   vlan  prlvl  age    state      Time left
ARP 10.0.10.10               5254.0012.ab01      Gi1/0/1     10    0005   12s    REACHABLE  290 s
L   10.0.99.2                5254.0012.cd99      Vl99        99    0100   41mn   REACHABLE
```

## 11. Troubleshooting Scenarios

**Fault A — Audit says compliant, but no wired clients appear**

- *Break it:* attach the policy only with `device-tracking` defaults on a trunk, or create `device-tracking policy CC-IPDT` without `tracking enable`.
- *Symptoms:* `show device-tracking database` shows entries without reachability tracking, or entries age out; client data is incomplete.
- *Diagnose:* `show device-tracking policy CC-IPDT` (tracking setting, targets).
- *Fix:* `tracking enable` in the policy, attached to access ports. Extend `readiness_check.py` to check the policy body — a compliance rule that is too shallow is itself a finding.

**Fault B — Remediation breaks management access**

- *Break it:* add `line vty 0 4` / `access-class CC-MGMT in` to the remediation while you manage the device from another host.
- *Symptoms:* your SSH session from a different address is refused after the paste.
- *Fix:* review generated remediation before pushing it; in Catalyst Center, preview the template and use a staged rollout (pilot sites first).

**Fault C — Baseline alerts on everything during the first week**

- *Break it:* `python3 baseline.py ../data/hq-onboarding-hourly.csv --days 2 --k 1.5`.
- *Symptoms:* dozens of anomalies — too little history and too narrow a band.
- *Fix:* learn for at least one full weekly cycle and choose K and min-rise to match the noise; AI-driven baselines in Catalyst Center also need a learning period before issues are raised.

**Fault D — Design validates but devices can never comply**

- *Break it:* set `syslog.source_interface_by_role.access-switch: Loopback0` in the design.
- *Symptoms:* every Layer 2 access switch is permanently non-compliant (no loopback to source from).
- *Fix:* design rules must reflect platform roles; keep role-specific exceptions explicit.

## 12. Final Solution

The corrected intent (`design/assurance-intent.yaml`) passes all seven criteria. Remediation
brought BR1-R1 and BR1-SW1 to COMPLIANT ([R1](configs/final/R1.cfg) · [SW1](configs/final/SW1.cfg)):
loopback/SVI-sourced informational syslog, NTP, SNMPv3 authPriv only, NETCONF, IPFIX with
application data to UDP 6007 applied on the user interface, and SISF device-tracking on every
access port. The baseline analysis shows the static 3000 ms rule raises four routine 08:00 alerts
and misses the two real problems, while the per-hour baseline catches both (21 Dec 14:00, 22 Dec
03:00–04:00) with two noise events that a higher min-rise removes one of.

## 13. Lessons Learned

- Assurance quality is a configuration-compliance problem: write the intent down and audit against it continuously.
- Generated remediation must be reviewed and rolled out in stages.
- Device-tracking (SISF) is what gives Catalyst Center wired client visibility.
- Static thresholds fit binary or safety KPIs; time-of-day-dependent KPIs need learned baselines — the reason AI-driven issues exist.
- Baselines need learning time and tuning; they reduce noise but do not remove it.

## 14. Cleanup and Reset

1. R1/SW1: to repeat the lab, re-apply the gaps from `captures/BR1-R1.txt` on R1 and remove `device-tracking attach-policy CC-IPDT` from SW1 Gi1/0/2; or `write erase` and reload both.
2. CC-STANDIN: `pkill nfcapd`, stop `snmptrapd`, delete `scripts/remediation/`, `captures/R1.txt`, `captures/SW1.txt`, `__pycache__` and `.pytest_cache`.
3. Restore `design/assurance-intent-draft.yaml` from version control (`git checkout -- design/assurance-intent-draft.yaml`) if you edited it in place.
4. GNS3: stop the nodes and delete the project, or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-08-assurance-compliance-ai-baselines --replace`. CML: Stop → Wipe → Delete.
