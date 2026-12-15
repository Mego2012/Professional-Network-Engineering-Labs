# Lab 15-04 — SNMP in Operations: MIB Views, Utilisation Polling, Traps versus Informs

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-15-04-snmp-polling-traps-informs` |
| Track / Module | CCNA — [15 Device Management](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML (4 nodes: fits CML-Free); not Packet Tracer |
| Requirements | 2 x Cisco IOSv 15.9 + 1 x IOSvL2 15.2 (CML licence or own images; CML-Free uses IOL); free Ubuntu with net-snmp; Wireshark — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 4.4 |
| Validation status | Static review — not executed on an emulator; all output is representative |

## 1. Objective

- Explain the SNMP roles (manager, agent, MIB, OID) and the message types (Get, GetNext/GetBulk, Trap, Inform, Response) with your own captures.
- Restrict what a manager can read with an SNMPv3 view and prove what the view hides.
- Turn raw counters into an operational metric: calculate link utilisation from two `ifHCOutOctets` samples and check it against the router.
- Compare traps and informs: delivery, acknowledgement, retries and why SNMPv3 traps need the agent's engine ID on the receiver.
- Keep interface indexes stable across reloads so that NMS graphs do not swap interfaces.

## 2. Scenario

Lab [15-01](../ccna-lab-15-01-syslog-snmpv3-backup/README.md) put a basic SNMPv3 baseline in place. The NOC now
wants to use it: a utilisation graph for the WAN link, alerts when a link goes down, and assurance that the
monitoring account cannot read routing or ARP tables. Last month a link-down alert was lost when the NMS was
restarting, and after a router reload the graphs of two interfaces were swapped. You must build the NOC's
polling and alerting, measure, and explain both incidents.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | SNMPv3 agent, sends **informs** | Cisco IOSv 15.9 | not suitable | 1 |
| R2 | SNMPv3 agent, sends **traps** | Cisco IOSv 15.9 | not suitable | 1 |
| SW1 | Management switch, SNMPv3 agent | Cisco IOSvL2 15.2 | not suitable | 1 |
| NMS1 | SNMP manager and trap receiver | Ubuntu 22.04 container or VM | not suitable | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 x2 and IOSvL2 15.2 — licensed Cisco images included with CML; CML-Free substitutes IOL/IOL-L2. 4 nodes fit CML-Free.
- NMS1 (free): `sudo apt install snmp snmptrapd snmp-mibs-downloader tcpdump`, then comment out the `mibs :` line in `/etc/snmp/snmp.conf` so names such as `IF-MIB::ifDescr` resolve.
- Wireshark (free) on the emulator host. SNMPv3 authPriv payloads are encrypted; the header (version, message flags, engine ID, user name) stays readable.
- Packet Tracer only supports SNMPv1/v2c Get/Set from a PC MIB browser, so it is not suitable.

## 4. Topology

```mermaid
flowchart LR
    NMS1["NMS1<br/>10.0.99.100<br/>snmpget/walk · snmptrapd UDP 162"] -- "eth0 — Gi0/2" --- SW1["SW1<br/>Vlan99 10.0.99.11"]
    SW1 -- "Gi0/0 — Gi0/0" --- R1["R1<br/>10.0.99.1<br/>informs"]
    SW1 -- "Gi0/1 — Gi0/0" --- R2["R2<br/>10.0.99.2<br/>traps"]
    R1 -- "Gi0/1 .1 — .2 Gi0/1<br/>10.255.12.0/30<br/>measured link" --- R2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Description |
|---|---|---|---|
| R1 | Gi0/0 | 10.0.99.1/24 | Management |
| R1 | Gi0/1 | 10.255.12.1/30 | WAN (measured) |
| R2 | Gi0/0 | 10.0.99.2/24 | Management |
| R2 | Gi0/1 | 10.255.12.2/30 | WAN |
| SW1 | Vlan99 | 10.0.99.11/24 (gw 10.0.99.1) | Management |
| NMS1 | eth0 | 10.0.99.100/24 | SNMP manager |

## 6. VLAN Table

| VLAN | Name | Subnet | Ports | Notes |
|---|---|---|---|---|
| 99 | MGMT | 10.0.99.0/24 | SW1 Gi0/0–2 | R1, R2, NMS1 |
| 666 | BLACKHOLE | — | SW1 Gi0/3, Gi1/0–3 | Unused, shutdown |

## 7. Configuration Files

| Device | Initial | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — SNMPv3 agent with a restricted view (R1, R2, SW1)**

```text
R1(config)# ip access-list standard SNMP-NMS
R1(config-std-nacl)# permit host 10.0.99.100
R1(config)# snmp-server view NOC-VIEW 1.3.6.1.2.1.1 included
R1(config)# snmp-server view NOC-VIEW 1.3.6.1.2.1.2 included
R1(config)# snmp-server view NOC-VIEW 1.3.6.1.2.1.31 included
R1(config)# snmp-server group NOC-RO v3 priv read NOC-VIEW access SNMP-NMS
R1(config)# snmp-server user nocpoll NOC-RO v3 auth sha <auth-secret> priv aes 128 <priv-secret>
R1(config)# snmp-server ifindex persist
```

The three subtrees are `system` (1.3.6.1.2.1.1), `interfaces` (…2, the ifTable) and `ifMIB` (…31, the ifXTable with
64-bit counters and `ifHighSpeed`). The committed configs use `CHANGE_ME_LAB_ONLY`; type your own secrets.

On NMS1 keep the secrets out of the shell history and command lines of other users:

```bash
read -rsp 'auth: ' SNMP_AUTH; echo; read -rsp 'priv: ' SNMP_PRIV; echo
export SNMP_AUTH SNMP_PRIV
V3=(-v3 -l authPriv -u nocpoll -a SHA -A "$SNMP_AUTH" -x AES -X "$SNMP_PRIV")
snmpget "${V3[@]}" 10.0.99.1 SNMPv2-MIB::sysName.0 SNMPv2-MIB::sysUpTime.0
```

**Task 2 — Walk the MIB and prove the view**

```bash
snmpwalk "${V3[@]}" 10.0.99.1 SNMPv2-MIB::system
snmpwalk "${V3[@]}" 10.0.99.1 IF-MIB::ifDescr
snmpwalk "${V3[@]}" 10.0.99.1 IF-MIB::ifOperStatus
snmpbulkwalk "${V3[@]}" 10.0.99.1 IF-MIB::ifXTable | head -20
snmpwalk "${V3[@]}" 10.0.99.1 IP-MIB::ipNetToMediaPhysAddress     # ARP table: outside the view
snmpwalk "${V3[@]}" 10.0.99.1 1.3.6.1.2.1.4.24                     # IP forwarding table: outside the view
```

Record the ifIndex of Gi0/1 (you need it in Task 3). The last two walks return no data (`No Such Object` /
`No more variables left in this MIB View`) — the view, not the ACL, is what blocks them. Capture one `snmpget` and
one `snmpbulkwalk` on the NMS1 link (`udp port 161`) and identify the PDU types and the plain-text fields of the
SNMPv3 header (`msgUserName`, `msgAuthoritativeEngineID`, flags *auth* and *priv*).

**Task 3 — Calculate link utilisation from counters**

Generate traffic and set a short load interval on R1 Gi0/1 (already in the final config):

```text
R1# ping 10.255.12.2 size 1500 repeat 100000 timeout 0
```

While it runs, take two samples of the 64-bit output counter, 30 seconds apart (replace `2` with the ifIndex you
recorded):

```bash
snmpget "${V3[@]}" -Oqv 10.0.99.1 IF-MIB::ifHCOutOctets.2 IF-MIB::ifHighSpeed.2; sleep 30
snmpget "${V3[@]}" -Oqv 10.0.99.1 IF-MIB::ifHCOutOctets.2
```

Calculate:

```text
utilisation % = (octets2 − octets1) × 8 / (Δt × ifHighSpeed × 1,000,000) × 100
example: (412,880,100 − 404,780,100) × 8 / (30 × 1000 × 10^6) × 100 = 0.216 %  (≈ 2.16 Mb/s)
```

Compare your bits-per-second figure with `show interfaces Gi0/1 | include output rate` on R1 (30-second average).
The two should agree within a few percent. Answer: why does the NOC poll `ifHCOutOctets` instead of `ifOutOctets`
(a 32-bit counter wraps after about 34 seconds at 1 Gb/s)?

**Task 4 — Traps from R2, informs from R1**

```text
R2(config)# snmp-server enable traps snmp linkdown linkup
R2(config)# snmp-server host 10.0.99.100 version 3 priv nocpoll
R1(config)# snmp-server enable traps snmp linkdown linkup
R1(config)# snmp-server host 10.0.99.100 informs version 3 priv nocpoll
```

On NMS1 configure the receiver. Informs need only the user (the NMS is the authoritative side and the router
discovers its engine ID); traps also need the **sending agent's** engine ID, because for a trap the agent is
authoritative. Read R2's engine ID with `R2# show snmp engineID`, then:

```bash
sudo tee /etc/snmp/snmptrapd.conf >/dev/null <<EOF
createUser nocpoll SHA "$SNMP_AUTH" AES "$SNMP_PRIV"
createUser -e 0x<R2-engine-ID> nocpoll SHA "$SNMP_AUTH" AES "$SNMP_PRIV"
authUser log nocpoll
EOF
sudo systemctl restart snmptrapd
sudo journalctl -u snmptrapd -f
```

Test: shut and re-enable R1 Gi0/1 and then R2 Gi0/1. Each produces linkDown/linkUp notifications. Capture
`udp port 162`: the R1 informs are answered by a Response PDU from NMS1; the R2 traps are not answered.

**Task 5 — The lost alert**

Stop the receiver (`sudo systemctl stop snmptrapd`), flap both Gi0/1 interfaces, wait 20 seconds, then start it
again. Check `show snmp` on R1 and R2 (notification counters) and the snmptrapd log: R1 keeps retrying its
informs until it gets a response or gives up after its retry limit (`show snmp host` shows the settings), so the
alert can still arrive; R2's traps were sent once and are gone. Write one sentence on the cost of informs (state
kept on the router, more traffic).

**Task 6 — Stable ifIndex values**

```text
R1# show snmp mib ifmib ifindex
```

Explain how `snmp-server ifindex persist` stores the ifIndex-to-interface mapping in NVRAM so that a reload,
added module or new loopback does not renumber interfaces and swap NMS graphs (the second incident in the scenario).

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `show snmp group` / `show snmp user` | R1, R2, SW1 | Group NOC-RO v3 priv with view NOC-VIEW and ACL SNMP-NMS; user with SHA/AES-128 |
| `show snmp view \| include NOC` | R1 | The three included subtrees |
| `snmpget ... sysName.0 sysUpTime.0` | NMS1 | Authenticated, encrypted polling works |
| `snmpwalk ... 1.3.6.1.2.1.4.24` | NMS1 | No data: the view hides routing information |
| Utilisation calculation vs `show interfaces Gi0/1 \| include rate` | NMS1, R1 | Counter-based metric matches the router's own rate |
| `show snmp host` | R1, R2 | R1 type inform, R2 type trap, both v3 priv to 10.0.99.100 |
| snmptrapd log / capture `udp port 162` | NMS1 | linkDown/linkUp received; informs acknowledged, traps not |
| `show snmp mib ifmib ifindex` | R1 | ifIndex mapping; persistence enabled |

## 10. Expected Output

Representative output.

```text
NMS1$ snmpwalk "${V3[@]}" 10.0.99.1 IF-MIB::ifDescr
IF-MIB::ifDescr.1 = STRING: GigabitEthernet0/0
IF-MIB::ifDescr.2 = STRING: GigabitEthernet0/1
IF-MIB::ifDescr.3 = STRING: GigabitEthernet0/2
IF-MIB::ifDescr.4 = STRING: GigabitEthernet0/3
IF-MIB::ifDescr.5 = STRING: Null0

NMS1$ snmpwalk "${V3[@]}" 10.0.99.1 1.3.6.1.2.1.4.24
IP-FORWARD-MIB::ipForward = No Such Object available on this agent at this OID
```

```text
R1# show snmp group
groupname: NOC-RO                           security model:v3 priv
contextname: <no context specified>         storage-type: nonvolatile
readview : NOC-VIEW                         writeview: <no writeview specified>
notifyview: <no notifyview specified>
row status: active      access-list: SNMP-NMS

R1# show snmp host
Notification host: 10.0.99.100  udp-port: 162   type: inform
user: nocpoll   security model: v3 priv
```

```text
NMS1$ sudo journalctl -u snmptrapd -n 3
snmptrapd[812]: 2026-12-15 10:22:41 10.0.99.2 [UDP: [10.0.99.2]:57311->[10.0.99.100]:162]:
DISMAN-EVENT-MIB::sysUpTimeInstance = Timeticks: (412233) 1:08:42.33  SNMPv2-MIB::snmpTrapOID.0 = OID: IF-MIB::linkDown
IF-MIB::ifIndex.2 = INTEGER: 2  IF-MIB::ifDescr.2 = STRING: GigabitEthernet0/1  IF-MIB::ifType.2 = INTEGER: ethernetCsmacd(6)
```

## 11. Troubleshooting Scenarios

**Fault A — v3 traps silently discarded**

- *Break it:* remove the `createUser -e 0x<R2-engine-ID> ...` line from snmptrapd.conf and restart it.
- *Symptoms:* R1's informs are logged; R2's traps arrive in a capture on NMS1 but are never logged.
- *Diagnose:* `tcpdump -n -i eth0 udp port 162` shows packets from 10.0.99.2; run `snmptrapd -f -Lo -Dusm` to see the USM error about an unknown engine ID / user.
- *Root cause:* for SNMPv3 traps the receiver must know the user under the sender's engine ID; informs use the receiver's own engine ID.
- *Fix:* add the line with the correct engine ID from `show snmp engineID`.

**Fault B — Polling times out for one device**

- *Break it:* on SW1 change the ACL to `permit host 10.0.99.200`.
- *Symptoms:* `snmpget` to 10.0.99.11 returns `Timeout: No Response`; R1 and R2 answer.
- *Diagnose:* `show snmp group` (ACL name), `show access-lists SNMP-NMS` (no matches for .100); the agent sends nothing back.
- *Root cause:* the group's access list does not include the NMS.
- *Fix:* `permit host 10.0.99.100`.

**Fault C — Utilisation graph shows impossible values**

- *Break it:* poll `IF-MIB::ifOutOctets` (32-bit) every 5 minutes on a busy link (calculation only — the lab link is too slow to wrap).
- *Symptoms:* negative or absurdly large deltas at irregular intervals.
- *Diagnose:* calculate the wrap time: 2^32 × 8 / link speed (34 s at 1 Gb/s, 5.7 minutes at 100 Mb/s).
- *Root cause:* the 32-bit counter wrapped more than once between polls.
- *Fix:* use `ifHCOutOctets` (64-bit) with SNMPv2c/v3, or poll faster than the wrap time.

## 12. Final Solution

All three devices run SNMPv3 authPriv with a read-only view limited to the system, interfaces and ifMIB subtrees,
accept polling only from NMS1, keep ifIndex values persistent, and send linkDown/linkUp notifications — informs
from R1, traps from R2 and SW1. NMS1 logs both after the engine-ID requirement for traps is met, and
the utilisation calculation matches the router's own counters. Configs: [R1](configs/final/R1.cfg) ·
[R2](configs/final/R2.cfg) · [SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- SNMP is how an NMS reads state (Get/GetBulk on UDP 161) and how devices push events (Trap/Inform to UDP 162); the MIB defines what can be read.
- Views limit *what* a user can read; ACLs limit *who* can ask. Use both.
- Counters are raw material: utilisation is a delta over time divided by speed. Use 64-bit counters on fast links.
- Traps are fire-and-forget; informs are acknowledged and retried at the cost of router memory and extra packets.
- SNMPv3 traps need the agent's engine ID on the receiver — the most common reason v3 traps "disappear".

> **ملاحظة:** الـ Trap يُرسل مرة واحدة دون تأكيد، أما الـ Inform فيُعاد إرساله حتى يصل رد من مدير SNMP.

### References

- RFC 3411 — An Architecture for Describing SNMP Management Frameworks: <https://www.rfc-editor.org/rfc/rfc3411>
- RFC 3414 — User-based Security Model for SNMPv3: <https://www.rfc-editor.org/rfc/rfc3414>
- RFC 2863 — The Interfaces Group MIB: <https://www.rfc-editor.org/rfc/rfc2863>
- Net-SNMP snmptrapd.conf manual: <https://www.net-snmp.org/docs/man/snmptrapd.conf.html>

## 14. Cleanup and Reset

1. **Stop traffic** on R1 (Ctrl+Shift+6) and make sure both Gi0/1 interfaces are `no shutdown`.
2. **Remove SNMP from the devices** if you keep the topology: `no snmp-server host 10.0.99.100 ...`, `no snmp-server user nocpoll NOC-RO v3`, `no snmp-server group NOC-RO v3 priv`, `no snmp-server view NOC-VIEW`, `no snmp-server ifindex persist`; or `write erase`, `reload` and paste [configs/initial](configs/initial/).
3. **NMS1:** remove the lab lines from `/etc/snmp/snmptrapd.conf`, restart snmptrapd, `unset SNMP_AUTH SNMP_PRIV V3` and close the shell so the secrets leave memory.
4. **Emulator project.** GNS3: delete the project or rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs --configs initial`.
   CML: stop, wipe and delete the lab.
