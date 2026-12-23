# Lab 20-06 — Catalyst Center Basics: Device Readiness for Discovery and Assurance, and Health Scores

**Scope:** Exam — ENCOR 350-401 v1.2 (4.5 describe how Cisco Catalyst Center is used to apply network configuration, monitoring and management)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-20-06-catalyst-center-readiness-health-scores` |
| Track / Module | CCNP ENCOR — [20 Network Assurance](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Cat8000v 17.9+, Ubuntu stand-in, Linux container (3 nodes, CML-Free); **no Catalyst Center appliance needed** — optional DevNet always-on sandbox for the GUI. See lab.yaml `requirements` |
| Exam mapping | ENCOR 350-401 v1.2 — 4.5 |
| Validation status | Static review — router config checked by `tools/lint_configs.py`; `cc_health.py` executed against the bundled data; not executed on an emulator |

## 1. Objective

- List what Catalyst Center needs from a device to **discover** it (CLI and SNMP credentials, reachability), **manage** it (inventory, configuration) and **assure** it (syslog, SNMP traps, NetFlow/IPFIX, NTP, NETCONF).
- Configure those prerequisites on an IOS XE router and prove each data source arrives at a collector.
- Relate each configuration block to the Catalyst Center workflow that would normally push it (Design → Network Settings, Telemetry, Device Credentials).
- Calculate device health (lowest KPI), network health (% Good devices) and client health (% Good clients) from Catalyst Center–style JSON and check the results.
- Trace a Poor health score back to its KPI and to the device-side event that caused it.

## 2. Scenario

The company is buying Catalyst Center. Before the appliance arrives, the network team must prove
that the branch routers are **ready**: Catalyst Center discovers devices over SSH/SNMP, then builds
health scores from syslog, SNMP, NetFlow and streaming data. You prepare BR1-R1 against a Linux
"stand-in" that listens on the same ports, and you practise reading the health dashboards using an
export from the vendor's demo system so that the NOC knows what "67 % network health" means.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 (BR1-R1) | Branch router being prepared | Cat8000v 17.9+ | 1 |
| CC-STANDIN | Listens where Catalyst Center would: NTP 123, syslog UDP 514, SNMP traps UDP 162, NetFlow/IPFIX UDP 6007; runs SNMP/SSH/NETCONF checks and `cc_health.py` | Ubuntu 22.04/24.04 | 1 |
| PC1 | Generates user traffic | Alpine/Ubuntu container | 1 |

Optional: the Cisco DevNet Catalyst Center always-on sandbox (free, read-only) to look at the real
Assurance → Health dashboards. Nothing in the graded tasks depends on it.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1 10.0.10.10"] -- "10.0.10.0/24 — Gi2 .1" --- R1["R1 / BR1-R1 Cat8000v<br/>Lo0 10.0.0.1 (management address)"]
    R1 -- "Gi1 .1 — 10.0.99.0/24" --- CC["CC-STANDIN 10.0.99.20<br/>NTP · syslog 514 · traps 162<br/>IPFIX 6007 · SSH/NETCONF client"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Loopback0 | 10.0.0.1/32 | Management address Catalyst Center would discover; source of syslog, traps and IPFIX |
| R1 | Gi1 | 10.0.99.1/24 | Management segment |
| R1 | Gi2 | 10.0.10.1/24 | Users |
| CC-STANDIN | eth0 | 10.0.99.20/24, gw 10.0.99.1 | Collector stand-in (`ip route add 10.0.0.0/16 via 10.0.99.1` if the gateway is not the default) |
| PC1 | eth0 | 10.0.10.10/24, gw 10.0.10.1 | User |

## 6. VLAN Table

Not applicable — two routed segments, no Layer 2 segmentation.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 ready for discovery, management and assurance |
| [data/device-health.json](data/device-health.json), [data/network-health.json](data/network-health.json), [data/client-health.json](data/client-health.json) | Representative Catalyst Center–style exports (written for this lab, not captured) |
| [scripts/cc_health.py](scripts/cc_health.py) | Recomputes health scores (`report`) and grades your answers (`check`) |
| [scripts/answers-template.yaml](scripts/answers-template.yaml) | Your answers for Task 7 |

CC-STANDIN preparation:

```bash
sudo apt install -y chrony rsyslog snmp snmptrapd nfdump tcpdump netcat-openbsd python3-yaml
echo "allow 10.0.0.0/8" | sudo tee -a /etc/chrony/chrony.conf && sudo systemctl restart chrony
sudo sed -i 's/^#module(load="imudp")/module(load="imudp")/; s/^#input(type="imudp" port="514")/input(type="imudp" port="514")/' /etc/rsyslog.conf
sudo systemctl restart rsyslog
mkdir -p ~/cc-flows && nfcapd -w ~/cc-flows -p 6007 -D
```

## 8. Implementation Steps

**Task 1 — Discovery prerequisites.** Catalyst Center discovers a device by IP range or CDP/LLDP,
logs in over SSH with a CLI credential, and reads it with SNMP. On R1 configure: `ip domain name`,
the local user `ccadmin` with privilege 15 (replace `CHANGE_ME_LAB_ONLY`), `aaa new-model` with
local login/exec authorisation, `ip ssh version 2`, `crypto key generate rsa modulus 2048` (exec
command, run once), the `CC-MGMT` ACL and `line vty 0 4` with `access-class CC-MGMT in` and
`transport input ssh`. Prove it from CC-STANDIN: `ssh ccadmin@10.0.0.1 "show version | include
Version"` lands at privilege 15 (`show privilege`).

**Task 2 — SNMPv3 read/write credential.** Configure `CC-VIEW`, `CC-GRP` (`priv`, read and write
view, `access CC-MGMT`) and the user `ccsnmp` (SHA/AES-128, lab keys of your own). Catalyst Center
uses SNMP to build inventory. Prove it: `snmpget -v3 -l authPriv -u ccsnmp -a SHA -A "$AUTHKEY" -x
AES -X "$PRIVKEY" 10.0.0.1 SNMPv2-MIB::sysDescr.0 SNMPv2-MIB::sysObjectID.0`.

**Task 3 — NETCONF.** `netconf-yang`. Catalyst Center uses NETCONF (TCP 830) for some
features on IOS XE. Prove it: `nc -vz 10.0.0.1 830`, then on R1 `show netconf-yang status`.

**Task 4 — Time, syslog and traps.** `ntp server 10.0.99.20`, `logging source-interface Loopback0`,
`logging trap informational`, `logging host 10.0.99.20`, `snmp-server trap-source Loopback0`, the
`snmp-server enable traps` lines and `snmp-server host 10.0.99.20 version 3 priv ccsnmp`. Add a CPU
threshold notification: `process cpu threshold type total rising 80 interval 5 falling 40 interval
5`. On CC-STANDIN run `sudo tcpdump -ni eth0 'udp port 514 or udp port 162'` and shut/no shut Gi2:
syslog and linkDown/linkUp traps arrive from 10.0.0.1.

**Task 5 — Application-aware IPFIX to the collector port.** Configure `CC-APP-REC`, `CC-EXP`
(destination 10.0.99.20, source Loopback0, `transport udp 6007`, IPFIX, application option table)
and `CC-MON`, and apply the monitor input and output on Gi2. Generate traffic from PC1 (`ping
10.0.99.20`, `curl http://10.0.99.20` if a web server runs there). Verify `show flow exporter CC-EXP
statistics` on R1 and `nfdump -R ~/cc-flows -o long | head` on CC-STANDIN.

**Task 6 — Map configuration to workflows.** Fill in this table (deliverable 1). Menu names change
between releases; name the workflow area, not the exact click path.

| R1 configuration block | Who pushes it in a Catalyst Center deployment | Used for |
|---|---|---|
| CLI user, SSH, AAA | *you, before discovery* (Day 0 / PnP) | Discovery, configuration |
| SNMPv3 user/group | ... | ... |
| NTP, syslog host, trap host | ... | ... |
| Flow record/exporter/monitor | ... | ... |
| NETCONF | ... | ... |

Expected idea: credentials are entered in **Design → Network Settings → Device Credentials** and
used by **Discovery**; NTP/syslog/SNMP servers in **Network Settings → Network**; syslog, trap and
NetFlow destinations pointing at Catalyst Center itself are pushed by the **Telemetry** settings when
the device is assigned to a site and provisioned; only the bootstrap reachability must exist first.

**Task 7 — Read health scores by hand (deliverable 2).** Open the three files in `data/`. Using the
rules below, fill in `scripts/answers-template.yaml` **without running the report**:

- Device health = the **lowest** KPI score of the device; 1–3 Poor, 4–7 Fair, 8–10 Good. An unreachable device, or one without KPI data, is "No Health" and is excluded from the percentage.
- Network health = Good devices ÷ devices with a score × 100.
- Client health: wired = onboarding score; wireless = onboarding score, and once onboarded (≥ 8) the lower of onboarding and connectivity. Overall or site health = Good clients ÷ all clients × 100.

Then grade yourself and compare with the full report:

```bash
cd scripts
python3 cc_health.py check ../data answers-template.yaml
python3 cc_health.py report ../data
```

**Task 8 — From a score to a cause.** The export shows BR1-R1 as Poor with CPU as the limiting
KPI. Reproduce the device-side evidence on your R1: from PC1 run a flood the router must process
(`ping -f -s 1400 10.0.10.1` for 60 s, or `hping3 --flood` if installed) until `show processes cpu
sorted | include CPU` exceeds 80 %, and capture the CPU threshold notification on CC-STANDIN
(tcpdump on UDP 162 and `/var/log/syslog` for `%SYS-1-CPURISINGTHRESHOLD`). Stop the flood and see
the falling-threshold message. If the emulator cannot push R1 past 80 %, lower the rising threshold
to 20 % for the test and restore it afterwards. Write two sentences on how Catalyst Center would show
the same event (Device 360 KPI chart, an issue with suggested actions).

## 9. Verification

| Command / check | What it proves |
|---|---|
| `ssh ccadmin@10.0.0.1 "show privilege"` | CLI credential works at level 15 from the controller address only |
| `snmpget -v3 ... sysDescr.0 sysObjectID.0` | SNMPv3 credential Catalyst Center would use for inventory |
| `show netconf-yang status`, `nc -vz 10.0.0.1 830` | NETCONF available |
| `show ntp associations` | R1 synchronised to the collector |
| `tcpdump -ni eth0 'udp port 514 or udp port 162'` | Syslog and traps arrive from Loopback0 |
| `show flow exporter CC-EXP statistics`, `nfdump -R ~/cc-flows` | IPFIX arrives on UDP 6007 |
| `cc_health.py check ...` | Health calculations correct (6/6) |
| `%SYS-1-CPURISINGTHRESHOLD` at the collector | Device-side evidence behind the Poor CPU KPI |

## 10. Expected Output

`cc_health.py report` against the bundled data (this output was produced by running the script):

```text
Device     Score  Band      Worst KPI            Reported
HQ-CSW1       10  Good      cpu                  10
HQ-ASW1        4  Fair      interfaceLinkErrors  4
HQ-ASW2        9  Good      cpu                  9
HQ-WLC1        8  Good      cpu                  8
BR1-R1         2  Poor      cpu                  2
BR1-ASW1      10  Good      cpu                  10
BR2-R1         -  No Health -                    0

Network health: 67% (export says 67%) - good 4, fair 1, poor 1, no health 1
Client health:  50% overall
  Global/EMEA/Branch-1     33%
  Global/EMEA/HQ           60%
```

Representative device output:

```text
R1# show flow exporter CC-EXP statistics
Flow Exporter CC-EXP:
  Packet send statistics (last cleared 00:06:40 ago):
    Successfully sent:         44                    (51130 bytes)

R1# show netconf-yang status
netconf-yang: enabled
netconf-yang ssh port: 830
netconf-yang candidate-datastore: disabled
```

```text
Dec 22 10:14:02 10.0.0.1 ... %SYS-1-CPURISINGTHRESHOLD: Threshold: Total CPU Utilization(Total/Intr): 86%/41%, Top 3 processes(Pid/Util): ...
```

## 11. Troubleshooting Scenarios

**Fault A — Discovery would fail: SSH reaches the router but the session is not privileged**

- *Break it:* change the user to `privilege 1` and remove `aaa authorization exec default local`.
- *Symptoms:* `ssh ccadmin@10.0.0.1 "show privilege"` → level 1; `show running-config` is refused. Catalyst Center would mark the device as discovered with a CLI collection failure.
- *Fix:* privilege 15 (or exec authorisation that grants it) for the controller account.

**Fault B — Syslog and traps arrive from the wrong address**

- *Break it:* remove `logging source-interface Loopback0` and `snmp-server trap-source Loopback0`.
- *Symptoms:* tcpdump shows messages from 10.0.99.1 instead of 10.0.0.1. Catalyst Center correlates messages by the device's management address, so events would not attach to BR1-R1.
- *Fix:* source all telemetry from the management address used at discovery.

**Fault C — No flows at the collector**

- *Break it:* `transport udp 2055` in `CC-EXP`.
- *Symptoms:* exporter statistics increase, `~/cc-flows` stays empty; tcpdump shows UDP 2055.
- *Fix:* export to the collector's port (UDP 6007 for Catalyst Center).

**Fault D — Wrong health interpretation**

- *Break it:* average the KPIs instead of taking the lowest one.
- *Symptoms:* BR1-R1 appears Fair (average ≈ 7) and the CPU problem disappears from the dashboard summary; `cc_health.py check` fails `poor_devices`.
- *Fix:* health is driven by the worst KPI so that one failing component is never hidden.

## 12. Final Solution

BR1-R1 accepts SSH (privilege 15) and SNMPv3 only from the controller address, runs NETCONF, sends
NTP-synchronised syslog, link/config/CPU-threshold traps and application-aware IPFIX on UDP 6007,
all sourced from Loopback0 — exactly what discovery, inventory and assurance consume. The health
exercise gives 67 % network health (4 Good of 6 scored devices; BR2-R1 has no health), 50 % client
health overall and 33 % at Branch-1, with BR1-R1 Poor because of CPU. Config:
[R1](configs/final/R1.cfg).

## 13. Lessons Learned

- Catalyst Center needs only bootstrap reachability and credentials to discover a device; everything else can be provisioned from Network Settings and Telemetry.
- Assurance is only as good as its data sources: time, source addresses and collector ports matter.
- A health score is the worst KPI, so a single Poor KPI always shows.
- Network and client health are percentages of healthy members, not averages of scores.
- Always walk from the score to the KPI to the device evidence.

## 14. Cleanup and Reset

1. R1: `no process cpu threshold type total`, `no snmp-server host 10.0.99.20 version 3 priv ccsnmp`, `no snmp-server user ccsnmp CC-GRP v3`, `no snmp-server group CC-GRP v3 priv`, remove the interface `ip flow monitor CC-MON` lines, then `no flow monitor CC-MON`, `no flow exporter CC-EXP`, `no flow record CC-APP-REC`, `no logging host 10.0.99.20`, `no netconf-yang`.
2. CC-STANDIN: `pkill nfcapd`, `rm -rf ~/cc-flows`; delete your filled-in answers file if you share the lab folder.
3. GNS3: stop the nodes and delete the project, or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/20-network-assurance/labs/encor-lab-20-06-catalyst-center-readiness-health-scores --replace`. CML: Stop → Wipe → Delete.
