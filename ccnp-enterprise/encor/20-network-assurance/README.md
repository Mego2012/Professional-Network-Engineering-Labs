# Module 20 — Network Assurance: Monitoring, Telemetry and Troubleshooting Methodology

**Scope:** Exam — ENCOR 350-401 v1.2 (Network Assurance domain: debugs and conditional debugs, ping/traceroute, SNMP, syslog; Flexible NetFlow; SPAN/RSPAN/ERSPAN; IP SLA; model-driven telemetry; Catalyst Center assurance workflows)

## Learning Objectives

- Apply a structured troubleshooting methodology and use extended ping/traceroute, debugs and conditional debugs safely.
- Configure syslog (severity, buffering, remote hosts, timestamps) and SNMPv3 (authPriv, views, traps).
- Configure Flexible NetFlow (records, exporters, monitors) and interpret flow data.
- Configure local SPAN, RSPAN and ERSPAN and choose between them.
- Configure IP SLA operations, object tracking and reaction to drive routing failover.
- Explain model-driven telemetry (dial-in vs dial-out, periodic vs on-change, encodings, transports) and configure a dial-out subscription on IOS-XE.
- Describe Catalyst Center assurance (health scores, path trace, issues).

## Exam Mapping

| ENCOR v1.2 area | Topic | Where |
|---|---|---|
| Network Assurance | Diagnose problems using debugs, conditional debugs, traceroute, ping, SNMP, syslog | [Methodology](#troubleshooting-methodology), [Syslog](#syslog), [SNMP](#snmp) |
| Network Assurance | Configure and verify Flexible NetFlow | [Flexible NetFlow](#flexible-netflow) |
| Network Assurance | Configure SPAN/RSPAN/ERSPAN | [Traffic mirroring](#spanrspanerspan) |
| Network Assurance | Configure and verify IP SLA | [IP SLA](#ip-sla-and-object-tracking) |
| Network Assurance | Catalyst Center workflows for assurance | [Catalyst Center](#catalyst-center-assurance) |
| Network Assurance / Automation | Model-driven telemetry | [Telemetry](#model-driven-telemetry) |

NETCONF/RESTCONF configuration (formerly in this domain) is in [Module 18](../18-netconf-and-restconf/README.md).
Check the official [ENCOR exam topics](https://learningnetwork.cisco.com/s/encor-exam-topics) for v1.2 numbering.

## Key Concepts

### Troubleshooting methodology

```mermaid
flowchart LR
    A["1. Define the problem<br/>(who, what, since when, scope)"] --> B["2. Gather information<br/>(show, logs, NetFlow, telemetry, baseline)"]
    B --> C["3. Analyse & hypothesise<br/>(compare with baseline/docs)"]
    C --> D["4. Test hypothesis<br/>(one change at a time, plan rollback)"]
    D -->|"not solved"| B
    D -->|"solved"| E["5. Verify & document<br/>(root cause, fix, prevention)"]
```

Approaches: **top-down** (application first), **bottom-up** (physical first),
**divide-and-conquer** (start at the layer the evidence points to, usually L3 with ping),
**follow-the-path** (hop by hop with traceroute, CEF and ARP), **compare configurations**
(known-good vs failing) and **swap components**.

Tools by layer: `show interfaces` (errors, CRC, drops) → `show cdp/lldp neighbors` →
`show spanning-tree`, MAC table → `show ip route`, `show ip cef`, `show ip arp` →
extended `ping`/`traceroute` with source, size, DF bit, ToS → NetFlow/SPAN for traffic
proof → debugs as a last resort.

| Extended ping option | Diagnoses |
|---|---|
| `source Loopback0` | Return route to the source prefix |
| `size 1500 df-bit` (sweep) | MTU / fragmentation issues |
| `repeat 1000 timeout 1` | Intermittent loss |
| `tos 184` | QoS/policy treatment of EF traffic |
| `validate` | Data corruption |

### Debugging safely

- Debugs run in the control plane; on a busy router an unconditioned `debug ip packet` can saturate the CPU.
- Prefer `logging buffered` + `no logging console` while debugging; check `show processes cpu sorted`.
- Use **conditions**: `debug condition interface Gi3.10`, `debug condition ip 10.0.10.10`, `debug condition username alice`, or an ACL (`debug ip packet 110 detail`).
- On IOS-XE, the data-plane **Packet Tracer** (`debug platform condition ipv4 10.0.10.10/32 both`, `debug platform packet-trace packet 64`, `debug platform condition start`, `show platform packet-trace summary`) shows the forwarding decision for each packet — without the risk of process-level debugs.
- Always finish with `undebug all` and `debug condition` cleanup (`no debug condition all`).

### Syslog

| Level | Keyword | Example |
|---|---|---|
| 0 | emergencies | System unusable |
| 1 | alerts | Immediate action needed |
| 2 | critical | Hardware failure |
| 3 | errors | `%LINK-3-UPDOWN` |
| 4 | warnings | `%SEC_LOGIN-4-LOGIN_FAILED` |
| 5 | notifications | `%LINEPROTO-5-UPDOWN`, `%OSPF-5-ADJCHG` |
| 6 | informational | `%SYS-6-LOGGINGHOST_STARTSTOP` |
| 7 | debugging | debug output |

A configured level includes all **lower-numbered** (more severe) levels. Message format:
`seq: timestamp: %FACILITY-SEVERITY-MNEMONIC: text`. Accurate time (NTP) and
`service timestamps log datetime msec` are prerequisites for correlation.

### SNMP

| Version | Security | Notes |
|---|---|---|
| v1 / v2c | Community string in clear text | v2c adds GetBulk and 64-bit counters; avoid in production |
| **v3** | User-based security model: `noAuthNoPriv`, `authNoPriv`, **`authPriv`** (SHA + AES) | Views restrict OIDs; groups bind users to views |

Operations: Get/GetNext/GetBulk (manager → agent, UDP 161), Set, Trap/Inform (agent →
manager, UDP 162; informs are acknowledged). MIB objects are identified by OIDs
(`1.3.6.1.2.1.2.2.1.10` = ifInOctets).

### Flexible NetFlow

```mermaid
flowchart LR
    REC["flow record<br/>match = key fields (5-tuple, ToS, input if)<br/>collect = non-key (bytes, packets, timestamps)"] --> MON["flow monitor<br/>cache + timeouts"]
    EXP["flow exporter<br/>destination, source, UDP port, v9/IPFIX"] --> MON
    MON -->|"ip flow monitor X input/output"| IF["Interface"]
    IF -.->|"export UDP 2055 / 4739"| COL["Collector<br/>(nfdump, ntopng, Stealthwatch)"]
```

A flow is a unidirectional set of packets sharing the **key** fields. Traditional NetFlow
v5 had a fixed key; FNF lets you define records and supports NetFlow v9 and IPFIX
(templates). Cache timeouts: **active** (long flows exported periodically, default
1800 s; use 60 s) and **inactive** (idle flows, default 15 s). Uses: top talkers,
application visibility, capacity planning, security anomaly detection.

### SPAN/RSPAN/ERSPAN

| Type | Source → destination | Transport | Platforms |
|---|---|---|---|
| Local SPAN | Ports/VLANs → port on the **same switch** | Local copy | All Catalyst |
| RSPAN | Source switch → destination switch | Dedicated **RSPAN VLAN** (`remote-span`) across trunks | Catalyst switches (L2 path required) |
| ERSPAN | Any IP-reachable device → analyser IP | **GRE** encapsulated (protocol 0x88BE), routable | IOS-XE routers (ASR/ISR/Cat8000), Catalyst 9000, Nexus |

Gotchas: the destination port stops forwarding normal traffic; oversubscription drops
mirrored frames; RSPAN VLAN must be allowed on all trunks in the path and must not carry
users; ERSPAN adds ~50 bytes of overhead.

### IP SLA and object tracking

IP SLA generates synthetic probes (icmp-echo, udp-jitter, tcp-connect, http, dns,
path-echo) and measures RTT, loss, jitter, MOS. **Responders** (`ip sla responder`) add
accuracy for udp-jitter. **Object tracking** turns probe results into up/down state
used by static routes, PBR, HSRP/VRRP and EEM.

```mermaid
flowchart LR
    SLA["ip sla 10<br/>icmp-echo 203.0.113.2"] --> TR["track 10 ip sla 10 reachability<br/>delay down 10 up 30"]
    TR --> RT["ip route 0.0.0.0 0.0.0.0 203.0.113.2 track 10"]
    RT -->|"track down"| FL["floating default via ISP2<br/>AD 250 installed"]
```

`reachability` = up when the operation succeeds; `state` = up only when return code OK
(OverThreshold counts as down).

### Model-driven telemetry

SNMP polling is slow (minutes), CPU-intensive and limited to MIBs. **Model-driven
telemetry (MDT)** streams YANG-modelled data (often operational models) as it changes or
at fixed intervals.

| Aspect | Options on IOS-XE |
|---|---|
| Who initiates | **Dial-in** (collector opens a NETCONF/gNMI session and subscribes; subscription dies with the session) vs **dial-out** (configured on the device; device connects to the receiver; persists across reloads) |
| Trigger | **Periodic** (`update-policy periodic <centiseconds>`) or **on-change** (`update-policy on-change`, only for models that support it) |
| Encoding | `encode-kvgpb` (key-value Google protocol buffers) for gRPC; XML for NETCONF |
| Transport | dial-out: `grpc-tcp`, `grpc-tls`; dial-in: NETCONF (`establish-subscription`), gNMI |
| Stream | `yang-push` (YANG data), `yang-notif-native` (native events) |
| Receiver stack | Telegraf (`cisco_telemetry_mdt` input) → InfluxDB/Prometheus → Grafana ("TIG" stack) |

```mermaid
sequenceDiagram
    participant R as R1 (IOS-XE)
    participant T as Telegraf 10.0.99.50:57000
    Note over R: telemetry ietf subscription 101 (dial-out)
    R->>T: gRPC (TCP) connection initiated by the device
    loop every 30 s
        R->>T: kvGPB message: cpu-utilization/five-seconds
    end
    loop every 60 s
        R->>T: kvGPB message: interfaces/interface/statistics
    end
```

### Catalyst Center assurance

Catalyst Center collects telemetry, SNMP, syslog, NetFlow and streaming data to compute
**health scores** (network, client, application), raise **issues** with suggested
actions, and run **path trace** (hop-by-hop path with ACL/QoS analysis), **Client 360**
and **Device 360** timelines, plus **Intelligent Capture** for wireless.

## Configuration Reference

### Syslog and NTP

```text
service timestamps log datetime msec localtime show-timezone
service timestamps debug datetime msec localtime show-timezone
ntp server 10.0.99.50
logging buffered 128000 debugging
logging console warnings
logging source-interface Loopback0
logging trap informational
logging host 10.0.99.50
```

### SNMPv3 authPriv

```text
ip access-list standard SNMP-NMS
 permit host 10.0.99.50
snmp-server view ASSURANCE-VIEW iso included
snmp-server group ASSURANCE-GRP v3 priv read ASSURANCE-VIEW access SNMP-NMS
snmp-server user nmsuser ASSURANCE-GRP v3 auth sha CHANGE_ME_LAB_ONLY priv aes 128 CHANGE_ME_LAB_ONLY
snmp-server host 10.0.99.50 version 3 priv nmsuser
snmp-server enable traps snmp linkdown linkup
snmp-server enable traps ipsla
```

SNMPv3 users are not displayed in `show running-config` (check `show snmp user`).

### Flexible NetFlow (IOS-XE)

```text
flow record FNF-REC
 match ipv4 tos
 match ipv4 protocol
 match ipv4 source address
 match ipv4 destination address
 match transport source-port
 match transport destination-port
 match interface input
 collect interface output
 collect counter bytes long
 collect counter packets long
 collect timestamp absolute first
 collect timestamp absolute last
flow exporter FNF-EXP
 destination 10.0.99.50
 source Loopback0
 transport udp 2055
 export-protocol netflow-v9
 template data timeout 60
flow monitor FNF-MON
 exporter FNF-EXP
 record FNF-REC
 cache timeout active 60
 cache timeout inactive 15
interface GigabitEthernet3.10
 ip flow monitor FNF-MON input
```

### SPAN / RSPAN / ERSPAN

```text
! Local SPAN (switch)
monitor session 1 source interface GigabitEthernet0/1 both
monitor session 1 destination interface GigabitEthernet0/3
!
! RSPAN: source switch
vlan 900
 remote-span
monitor session 2 source interface GigabitEthernet1/0/5 rx
monitor session 2 destination remote vlan 900
! RSPAN: destination switch
monitor session 2 source remote vlan 900
monitor session 2 destination interface GigabitEthernet1/0/24
!
! ERSPAN source (IOS-XE router)
monitor session 3 type erspan-source
 source interface GigabitEthernet1 both
 no shutdown
 destination
  erspan-id 10
  ip address 10.0.99.50
  origin ip address 10.0.0.1
```

### IP SLA with tracking and failover

```text
ip sla 10
 icmp-echo 203.0.113.2 source-interface GigabitEthernet1
 threshold 500
 timeout 1000
 frequency 10
ip sla schedule 10 life forever start-time now
track 10 ip sla 10 reachability
 delay down 10 up 30
ip route 0.0.0.0 0.0.0.0 203.0.113.2 track 10
ip route 0.0.0.0 0.0.0.0 198.51.100.2 250
```

### Model-driven telemetry, dial-out (IOS-XE 16.10+/17.x)

```text
netconf-yang
telemetry ietf subscription 101
 encoding encode-kvgpb
 filter xpath /process-cpu-ios-xe-oper:cpu-usage/cpu-utilization/five-seconds
 source-address 10.0.99.1
 stream yang-push
 update-policy periodic 3000
 receiver ip address 10.0.99.50 57000 protocol grpc-tcp
```

`update-policy periodic` is in **centiseconds** (3000 = 30 s).

## Verification Commands

| Command | Purpose |
|---|---|
| `show logging` | Buffer contents, levels, remote hosts and message counts |
| `show snmp user`, `show snmp group`, `show snmp host` | SNMPv3 configuration |
| `show flow monitor FNF-MON cache format table` | Current flows in the cache |
| `show flow exporter FNF-EXP statistics` | Packets sent to the collector, template refreshes |
| `show flow interface` | Monitors attached to interfaces |
| `show monitor session all` / `show monitor session 3 detail` | SPAN/ERSPAN sessions and state |
| `show ip sla statistics [id]` / `show ip sla configuration` | Probe results / settings |
| `show track [id]` | Tracked object state and history |
| `show telemetry ietf subscription all [detail]` | Subscription valid, filter, receiver |
| `show telemetry receiver all` / `show telemetry connection all` | Receiver connection state |
| `show debugging`, `show debug condition` | Active debugs and conditions |
| `show platform packet-trace summary` | IOS-XE data-plane packet trace results |

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| Collector receives no flows | Exporter source has no route to collector, UDP port mismatch, monitor applied in wrong direction, ACL on collector host |
| Flows appear only after 30 minutes | Active timeout left at default 1800 s |
| SNMPv3 `authorizationError` / timeouts | Wrong auth/priv algorithm or key, user in wrong group, view excludes OIDs, ACL denies NMS |
| Syslog timestamps unusable for correlation | No NTP, missing `msec`/time zone in `service timestamps` |
| Track never goes down although ISP1 is broken upstream | Probe target is the directly connected ISP interface; probe a far-end target instead |
| Telemetry subscription `Invalid` | Wrong XPath or model not supported; `netconf-yang` not enabled |
| Telemetry receiver `Connecting` | No route/source-address mismatch, collector not listening, firewall |
| ERSPAN traffic not seen | Analyser not decapsulating GRE/ERSPAN, destination unreachable, MTU drops |

## Knowledge Check

**Q1.** `logging trap warnings` is configured. Which severity levels are sent to the syslog server?

<details><summary>Answer</summary>

Levels 0–4 (emergencies, alerts, critical, errors, warnings).

</details>

**Q2.** What SNMPv3 security level provides both authentication and encryption?

<details><summary>Answer</summary>

`authPriv` (configured with the `priv` keyword on the group).

</details>

**Q3.** In Flexible NetFlow, what is the difference between `match` and `collect` fields?

<details><summary>Answer</summary>

`match` fields are key fields that define a unique flow; `collect` fields are non-key data gathered per flow (counters, timestamps, output interface).

</details>

**Q4.** Which mirroring method can send traffic across a routed network to an analyser?

<details><summary>Answer</summary>

ERSPAN, which GRE-encapsulates mirrored traffic to an IP destination. RSPAN needs a Layer 2 path with an RSPAN VLAN.

</details>

**Q5.** What is the difference between `track ... ip sla ... reachability` and `... state`?

<details><summary>Answer</summary>

Reachability is up whenever the operation succeeds (including over-threshold results). State is up only when the return code is OK; an over-threshold result makes it down.

</details>

**Q6.** What is the key difference between dial-in and dial-out telemetry?

<details><summary>Answer</summary>

Dial-in: the collector connects and creates the subscription dynamically (lost when the session ends). Dial-out: the subscription is configured on the device, which initiates the connection to the receiver and keeps it across reloads.

</details>

**Q7.** `update-policy periodic 6000` — how often is data sent?

<details><summary>Answer</summary>

Every 60 seconds (the value is in centiseconds).

</details>

**Q8.** Why use a conditional debug?

<details><summary>Answer</summary>

To limit debug output to a specific interface, host, user or ACL match, reducing CPU impact and noise on production devices.

</details>

**Q9.** Which extended ping options help find an MTU problem?

<details><summary>Answer</summary>

A size sweep with the DF bit set (`size`/sweep range and `df-bit`): packets larger than the path MTU fail with "M" (could not fragment) or time out.

</details>

**Q10.** Why should an IP SLA probe for ISP failover target something beyond the ISP's directly connected interface?

<details><summary>Answer</summary>

The directly connected ISP interface may stay reachable while the ISP's upstream network fails; a far-end target tests the path you actually depend on.

</details>

## Labs

| Lab | Description |
|---|---|
| [encor-lab-20-01-assurance-netflow-sla-telemetry](labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md) | Dual-ISP branch router with IP SLA/tracked default-route failover and udp-jitter, Flexible NetFlow to nfdump, SNMPv3 and syslog, local SPAN and ERSPAN, model-driven telemetry dial-out to Telegraf, and a guided debugging exercise. |

## References

- Flexible NetFlow Configuration Guide (IOS-XE) — <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/fnetflow/configuration/xe-16/fnf-xe-16-book.html>
- IP SLAs Configuration Guide — <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipsla/configuration/xe-16/sla-xe-16-book.html>
- Programmability Configuration Guide, Model-Driven Telemetry (IOS-XE 17) — <https://www.cisco.com/c/en/us/support/ios-nx-os-software/ios-xe-17/products-installation-and-configuration-guides-list.html>
- RFC 5424 — The Syslog Protocol — <https://www.rfc-editor.org/rfc/rfc5424>
- RFC 7011 — IPFIX Protocol — <https://www.rfc-editor.org/rfc/rfc7011>
- RFC 3414 — SNMPv3 User-based Security Model — <https://www.rfc-editor.org/rfc/rfc3414>

## ملخص بالعربية

**ضمان الشبكة (Network Assurance)** يعني معرفة حالة الشبكة قبل أن يشتكي المستخدمون، وحل المشكلات بمنهجية: تعريف المشكلة،
جمع المعلومات، وضع فرضية واختبارها بتغيير واحد في كل مرة، ثم التوثيق. نستخدم ping و traceroute الممتدين (المصدر، الحجم، DF-bit، ToS)،
والـ **debug** بحذر مع الشروط (**conditional debug**) أو أداة Packet Tracer في IOS-XE.

الأدوات: **Syslog** بمستويات 0 إلى 7 مع توقيت دقيق عبر NTP؛ و **SNMPv3** بمستوى authPriv؛ و **Flexible NetFlow**
المكوّن من flow record (حقول match و collect) و flow exporter و flow monitor؛ و **SPAN** المحلي و **RSPAN** عبر VLAN خاصة
و **ERSPAN** عبر نفق GRE إلى أي عنوان IP؛ و **IP SLA** لإرسال مجسات اصطناعية وربطها بـ **track** لتغيير المسار الافتراضي عند تعطل مزوّد الخدمة.

**Model-driven telemetry** يبث بيانات YANG بشكل دوري أو عند التغيير بدلاً من استطلاع SNMP البطيء؛ في وضع **dial-out**
يُعرَّف الاشتراك على الجهاز (`telemetry ietf subscription`) ويتصل الجهاز بالمستقبِل مثل Telegraf عبر gRPC بترميز kvGPB.
ويستخدم **Catalyst Center** كل هذه البيانات لحساب مؤشرات الصحة وتتبع المسار واقتراح الحلول.
