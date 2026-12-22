# Lab 06-08 — Edge-Host Fault Hunt: IP Phones, a Hypervisor and a Bonded Firewall Appliance

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-06-08-edge-host-fault-hunt` |
| Track / Module | CCNA — [06 VLANs and Trunking](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Cisco IOSvL2 15.2 (CML reference image; CML-Free uses IOL-L2); three free Linux nodes with iproute2; optional PoE switch + real phone for Fault 7 — details in section 3 |
| Exam mapping | CCNA 200-301 v2.0 — 2.2.c, 2.2.d, 2.2.e, 2.4, 2.5.d; CCNA 200-301 v1.1 — 2.1.a, 2.2.a, 2.2.c, 2.4, 2.5.d |
| Validation status | Static review — configurations and scripts not executed on an emulator |

## 1. Objective

- Troubleshoot edge ports for three device types — IP phone, virtualization host, network appliance — using evidence from **both** the switch and the end host.
- Recognise the voice-VLAN failure modes (wrong voice VLAN mode, voice VLAN pruned from the uplink) and prove the fix with tagged test traffic.
- Recognise the hypervisor-port failure modes (missing VM VLAN, native-VLAN mismatch for host management, BPDU guard triggered by a virtual switch).
- Recognise the appliance-bundle failure mode where one side runs LACP and the other a static bundle, and prove it from `/proc/net/bonding`.
- Work through layered faults in a sensible order and write a short root-cause note per fault.

Background: [Module 06 — Edge-host port profiles](../../README.md#edge-host-port-profiles); the clean profiles are built in
[Lab 06-06](../ccna-lab-06-06-edge-host-port-profiles/README.md) and [Lab 06-07](../ccna-lab-06-07-appliance-lacp-uplinks/README.md).

## 2. Scenario

Over a weekend a contractor re-cabled the server corner and re-applied "standard" port configurations on ASW1. On
Monday the service desk has these tickets:

| Ticket | Report |
|---|---|
| T1 | "Desk phones in the server corner show 'Registering' forever. The PCs behind them are fine." |
| T2 | "Hypervisor HV1 is completely unreachable and all its VMs are down — it started when the server team enabled a feature on the virtual switch." |
| T3 | "After HV1 came back: the new application VM (VM2, VLAN 130) has no network." |
| T4 | "HV1's management address 10.0.120.10 cannot be reached, but the VMs work." |
| T5 | "Internet access (via firewall FW1) is slow and about half of the connections fail." |

DSW1 is known good. All faults are on ASW1 or caused by an end host.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| DSW1 | Gateways for every VLAN, default route to FW1 | Cisco IOSvL2 15.2 | 1 |
| ASW1 | Access switch with the planted faults | Cisco IOSvL2 15.2 | 1 |
| DESK1 | IP phone + PC simulation ([DESK1.sh](scripts/DESK1.sh)) | Linux with iproute2 | 1 |
| HV1 | Virtualization host with VM1 and VM2 ([HV1.sh](scripts/HV1.sh)) | Ubuntu 22.04/24.04 cloud image | 1 |
| FW1 | Routed firewall appliance stand-in, 2-NIC LACP bond ([FW1.sh](scripts/FW1.sh)) | Ubuntu 22.04/24.04 cloud image | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSvL2 15.2 — licensed image included with CML; CML-Free substitutes IOL-L2. GNS3/EVE-NG need a legally obtained image.
- Linux nodes — free. They reproduce the frames of the real devices: DESK1 sends untagged (PC) and VLAN 20-tagged (phone) frames; HV1 sends tagged frames from its management interface and from VMs behind Linux bridges; FW1 runs an IEEE 802.3ad bond. See [Lab 06-06](../ccna-lab-06-06-edge-host-port-profiles/README.md) section 3 for why stand-ins are used.
- Optional, physical gear only: a PoE Catalyst with a real Cisco or LLDP-MED phone for Fault 7. IOSvL2 has no PoE and no phone image.
- Packet Tracer is not suitable (no LACP bond or VLAN-tagging hosts).
- 5 nodes — fits CML-Free.

## 4. Topology

```mermaid
flowchart TB
    DSW1["DSW1 (known good)<br/>SVIs .1 in VLAN 10,20,99,100,110,120,130<br/>default → 10.0.100.2"]
    ASW1["ASW1 (faults)<br/>Vlan99 10.0.99.11"]
    DESK1["DESK1<br/>PC 10.0.10.21 untagged<br/>phone 10.0.20.21 tag 20"]
    HV1["HV1<br/>mgmt eth0.120 10.0.120.10<br/>br110 → VM1 10.0.110.11<br/>br130 → VM2 10.0.130.11"]
    FW1["FW1 bond0 10.0.100.2<br/>'Internet' 198.51.100.1"]
    DSW1 == "Gi0/0 — Gi0/0 trunk, native 999" === ASW1
    ASW1 -- "Gi0/1 phone profile" --- DESK1
    ASW1 == "Gi0/2 hypervisor profile" === HV1
    ASW1 == "Gi1/0 + Gi1/1 = Po1<br/>— eth1 + eth2 = bond0" === FW1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Gateway | Description |
|---|---|---|---|---|
| DSW1 | Vlan10/20/99/100/110/120/130 | 10.0.*vlan*.1/24 | — | Gateways |
| ASW1 | Vlan99 | 10.0.99.11/24 | 10.0.99.1 | Management |
| DESK1 | eth0 / eth0.20 | 10.0.10.21/24 / 10.0.20.21/24 | 10.0.10.1 | PC / phone |
| HV1 | eth0.120 | 10.0.120.10/24 | 10.0.120.1 | Host management |
| VM1 (netns `vm1`) | vm1-eth0 | 10.0.110.11/24 | 10.0.110.1 | Web VM |
| VM2 (netns `vm2`) | vm2-eth0 | 10.0.130.11/24 | 10.0.130.1 | Application VM |
| FW1 | bond0 | 10.0.100.2/24 | — (10.0.0.0/16 via 10.0.100.1) | Inside |
| FW1 | inet0 | 198.51.100.1/32 | — | Simulated Internet host |

## 6. VLAN Table

| VLAN | Name | Subnet | Intended ASW1 edge ports |
|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | Gi0/1 data |
| 20 | VOICE | 10.0.20.0/24 | Gi0/1 voice (tagged) |
| 99 | MGMT | 10.0.99.0/24 | SVI only |
| 100 | FW-INSIDE | 10.0.100.0/24 | Po1 (Gi1/0, Gi1/1) |
| 110 | VM-WEB | 10.0.110.0/24 | Gi0/2 tagged |
| 120 | HV-MGMT | 10.0.120.0/24 | Gi0/2 tagged |
| 130 | VM-APP | 10.0.130.0/24 | Gi0/2 tagged |
| 666 | BLACKHOLE | — | unused ports |
| 999 | NATIVE-UNUSED | — | native VLAN of every trunk |

Intended uplink Gi0/0: allowed 10, 20, 99, 100, 110, 120, 130.

## 7. Configuration Files

| Device | Starting point | Final solution |
|---|---|---|
| DSW1 | use the final file (no fault) | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| ASW1 | [configs/initial/ASW1.cfg](configs/initial/ASW1.cfg) (broken) | [configs/final/ASW1.cfg](configs/final/ASW1.cfg) |
| DESK1 | [scripts/DESK1.sh](scripts/DESK1.sh) | same |
| HV1 | [scripts/HV1.sh](scripts/HV1.sh) + the "server team change" in Task 1 | [scripts/HV1.sh](scripts/HV1.sh) |
| FW1 | [scripts/FW1.sh](scripts/FW1.sh) | same |

Do not read `configs/initial/ASW1.cfg` before the hunt. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Load the incident.** Paste [DSW1.cfg](configs/final/DSW1.cfg) on DSW1 and
[configs/initial/ASW1.cfg](configs/initial/ASW1.cfg) on ASW1. Run the three scripts as root. Then reproduce the server
team's change on HV1 (it enables spanning tree on the virtual switch for VLAN 110):

```text
HV1$ sudo ip link set br110 type bridge stp_state 1
```

Wait 30 seconds and reproduce each ticket: DESK1 `ping -c 2 -I eth0.20 10.0.20.1` (T1); from DSW1 `ping 10.0.120.10`
and `ping 10.0.110.11` (T2); from DESK1 `for i in $(seq 1 20); do ping -c 1 -W 1 198.51.100.1 >/dev/null && echo ok || echo FAIL; done` (T5).

**Task 2 — Baseline the edge ports from the switch.** On ASW1 collect, before changing anything:

```text
show interfaces status
show interfaces status err-disabled
show logging | include BPDU|ERR|EC-
show interfaces trunk
show interfaces GigabitEthernet0/1 switchport
show interfaces GigabitEthernet0/2 switchport
show etherchannel summary
show lacp neighbor
show mac address-table dynamic
```

Write one line per edge port: *intended profile* (section 6) vs *observed*. Every difference is a candidate fault.

**Task 3 — Phone port (T1).** Compare `Voice VLAN:` in `show interfaces Gi0/1 switchport` with the design. On DESK1 run
`tcpdump -ni eth0 -e vlan` in one terminal and `ping -I eth0.20 10.0.20.1` in another: the frames leave tagged with
VLAN 20. Check `show mac address-table interface Gi0/1` — is the phone's VLAN 20 entry present? After fixing the port,
test again, and if the phone still cannot reach 10.0.20.1, follow VLAN 20 upstream: `show interfaces trunk` on ASW1
and on DSW1 (`Vlans allowed and active in management domain` and `Vlans in spanning tree forwarding state`), and
`show mac address-table vlan 20` on DSW1.

**Task 4 — Hypervisor port, first layer (T2).** `show interfaces status err-disabled` and the log tell you why Gi0/2
is down. Confirm on HV1 that the bridge is sending BPDUs:

```text
HV1$ cat /sys/class/net/br110/bridge/stp_state
HV1$ sudo tcpdump -ni eth0 -e -c 3 ether dst 01:80:c2:00:00:00
```

Remove the cause on the host first, then recover the port (`shutdown` / `no shutdown` on Gi0/2). Decide whether
`errdisable recovery cause bpduguard` is appropriate here and why the interval should not be short.

**Task 5 — Hypervisor port, VLANs (T3, T4).** With Gi0/2 up, test each VLAN separately from HV1:

```text
HV1$ ping -c 2 10.0.120.1                         # host management, VLAN 120
HV1$ sudo ip netns exec vm1 ping -c 2 10.0.110.1  # VM1, VLAN 110
HV1$ sudo ip netns exec vm2 ping -c 2 10.0.130.1  # VM2, VLAN 130
HV1$ sudo tcpdump -ni eth0 -e -c 6 arp            # are ARP replies tagged?
```

On ASW1 compare `show interfaces Gi0/2 switchport` (`Trunking Native Mode VLAN`, `Trunking VLANs Enabled`) and
`show interfaces trunk` with the profile. An ARP reply arriving **untagged** on HV1 while the host sends **tagged** VLAN
120 requests points to the native VLAN.

**Task 6 — Appliance bundle (T5).** On ASW1 `show etherchannel summary` and `show etherchannel 1 port-channel`
(Protocol column), `show lacp neighbor`. On FW1:

```text
FW1$ grep -E 'Slave Interface|Aggregator ID|Partner Mac' /proc/net/bonding/bond0
FW1$ ip -s link show eth1; ip -s link show eth2
```

A bond in 802.3ad mode that receives no LACPDUs puts each slave in its own aggregator and uses only one; frames the
switch hashes onto the other link are dropped. Fix the switch side, then wait for both slaves to share one aggregator.

**Task 7 — Fix in a safe order and re-test every ticket.** Suggested order: host-side cause of err-disable → recover
Gi0/2 → hypervisor VLANs → voice port → uplink allowed list → bundle (changing `channel-group` mode briefly removes the
members; do it in a maintenance window in production). Apply only the changes you can justify from evidence and
re-run the Task 1 tests after each fix.

**Task 8 — Close the incident.** Run the verification table in section 9, save (`copy running-config startup-config`)
and write one line per fault: ticket → evidence → root cause → fix → how to prevent it (template, profile, monitoring).

## 9. Verification

| # | Command / check | Device | Expected after the fix | Proves |
|---|---|---|---|---|
| 1 | `show interfaces Gi0/1 switchport` | ASW1 | `Access Mode VLAN: 10`, `Voice VLAN: 20 (VOICE)` | Phone profile correct |
| 2 | `show interfaces trunk` | ASW1 | Gi0/0 allowed 10,20,99,100,110,120,130; Gi0/2 allowed 110,120,130, native 999 | Uplink and hypervisor trunk lists |
| 3 | DESK1 `ping -I eth0.20 10.0.20.1` | DESK1 | Replies | T1 closed |
| 4 | `show mac address-table vlan 20` | DSW1 | DESK1's MAC learned on Gi0/0 | Voice VLAN crosses the uplink |
| 5 | `show interfaces status err-disabled` | ASW1 | Empty | Gi0/2 recovered |
| 6 | `cat /sys/class/net/br110/bridge/stp_state` | HV1 | `0` | Root cause of T2 removed on the host |
| 7 | HV1 `ping 10.0.120.1`; `ip netns exec vm1 ping 10.0.110.1`; `ip netns exec vm2 ping 10.0.130.1` | HV1 | All reply | T2, T3, T4 closed |
| 8 | `show etherchannel summary` | ASW1 | `Po1(SU) LACP Gi1/0(P) Gi1/1(P)` | Bundle negotiated with LACP |
| 9 | `grep 'Aggregator ID' /proc/net/bonding/bond0` | FW1 | Same ID on both slaves; partner MAC = ASW1 | Appliance uses both links |
| 10 | DESK1 20 × `ping -c 1 198.51.100.1` | DESK1 | 20 × ok | T5 closed |

## 10. Expected Output

Representative output during the hunt (MAC addresses and timers will differ):

```text
ASW1# show interfaces status err-disabled
Port      Name               Status       Reason               Err-disabled Vlans
Gi0/2     PROFILE-HYPERVISOR err-disabled bpduguard

ASW1# show logging | include BPDU
%SPANTREE-2-BLOCK_BPDUGUARD: Received BPDU on port Gi0/2 with BPDU Guard enabled. Disabling port.
%PM-4-ERR_DISABLE: bpduguard error detected on Gi0/2, putting Gi0/2 in err-disable state
```

```text
ASW1# show interfaces GigabitEthernet0/1 switchport | include Mode VLAN|Voice
Access Mode VLAN: 10 (USERS)
Voice VLAN: dot1p

ASW1# show interfaces GigabitEthernet0/2 switchport | include Native Mode|Enabled
Trunking Native Mode VLAN: 120 (HV-MGMT)
Trunking VLANs Enabled: 110,120
```

```text
ASW1# show etherchannel summary | begin Group
Group  Port-channel  Protocol    Ports
------+-------------+-----------+-----------------------------------------------
1      Po1(SU)          -        Gi1/0(P)    Gi1/1(P)

FW1$ grep -E 'Slave Interface|Aggregator ID|Partner Mac' /proc/net/bonding/bond0
Slave Interface: eth1
Aggregator ID: 1
    Partner Mac Address: 00:00:00:00:00:00
Slave Interface: eth2
Aggregator ID: 2
    Partner Mac Address: 00:00:00:00:00:00
```

After the fixes:

```text
ASW1# show etherchannel summary | begin Group
1      Po1(SU)         LACP      Gi1/0(P)    Gi1/1(P)

ASW1# show interfaces trunk | begin allowed on
Port        Vlans allowed on trunk
Gi0/0       10,20,99,100,110,120,130
Gi0/2       110,120,130
```

## 11. Troubleshooting Scenarios

The six faults are planted by `configs/initial/ASW1.cfg` and the Task 1 host change. Hidden answers:

<details>
<summary>Fault 1 — Voice VLAN in dot1p mode (T1)</summary>

- *Evidence:* `Voice VLAN: dot1p`; `show mac address-table interface Gi0/1` has only the VLAN 10 entry although DESK1 sends VLAN 20-tagged frames.
- *Root cause:* `switchport voice vlan dot1p` tells the phone to tag with VLAN 0 (priority only) and carry voice in the access VLAN; frames tagged with VLAN 20 are not accepted.
- *Fix:* `switchport voice vlan 20`.
</details>

<details>
<summary>Fault 2 — VLAN 20 pruned from the uplink (T1, second layer)</summary>

- *Evidence:* after Fault 1 the MAC is learned on ASW1 in VLAN 20, but `show interfaces trunk` on ASW1 lists Gi0/0 allowed `10,99,100,110,120,130`; DSW1 `show mac address-table vlan 20` is empty.
- *Root cause:* the contractor's allowed list omits the voice VLAN.
- *Fix:* `interface Gi0/0`, `switchport trunk allowed vlan add 20`.
</details>

<details>
<summary>Fault 3 — BPDU guard err-disabled the hypervisor port (T2)</summary>

- *Evidence:* `err-disabled bpduguard` on Gi0/2; HV1 `stp_state` = 1 on br110 and `tcpdump` shows BPDUs to 01:80:c2:00:00:00.
- *Root cause:* enabling STP on the Linux bridge (or on a VM that bridges two vNICs) makes the host send BPDUs; BPDU guard does exactly what it should.
- *Fix:* on HV1 `ip link set br110 type bridge stp_state 0`; on ASW1 `interface Gi0/2`, `shutdown`, `no shutdown`. Keep BPDU guard. Optionally `errdisable recovery cause bpduguard` with a long interval (300 s) so a repeated fault keeps the port mostly down.
</details>

<details>
<summary>Fault 4 — VM VLAN 130 missing on the hypervisor trunk (T3)</summary>

- *Evidence:* `Trunking VLANs Enabled: 110,120`; VM2's ARP requests leave HV1 tagged 130 but `show mac address-table vlan 130` on ASW1 is empty.
- *Fix:* `switchport trunk allowed vlan add 130`.
</details>

<details>
<summary>Fault 5 — Native VLAN 120 on the hypervisor trunk (T4)</summary>

- *Evidence:* `Trunking Native Mode VLAN: 120`; on HV1 `tcpdump -e arp` shows the ARP request leaving with `vlan 120` but the reply from 10.0.120.1 arriving **without** a tag, so it lands on `eth0`, not on `eth0.120`.
- *Root cause:* the switch sends native-VLAN frames untagged; the host expects VLAN 120 tagged. The VMs are unaffected because 110/130 are still tagged.
- *Fix:* `switchport trunk native vlan 999` (an unused VLAN; the host tags everything it uses).
</details>

<details>
<summary>Fault 6 — Static bundle facing an LACP appliance (T5)</summary>

- *Evidence:* Po1 protocol `-`, members `(P)`, `show lacp neighbor` empty; FW1 slaves in different aggregators with partner MAC 00:00:00:00:00:00.
- *Root cause:* `channel-group 1 mode on` sends no LACPDUs. The switch hashes flows over both links; the bond uses only one aggregator and drops what arrives on the other.
- *Fix:* `interface range Gi1/0 - 1`, `channel-group 1 mode active`.
</details>

**Fault 7 — optional, physical gear only: phone gets no voice VLAN or no power**

- *Break it:* on a PoE Catalyst with a real phone, `interface Gi1/0/1`, `no cdp enable` (Cisco phone) or `no lldp transmit` (LLDP-MED phone); separately, `power inline never`.
- *Symptoms:* without CDP/LLDP the phone never learns VLAN 20 and boots in the data VLAN; with `power inline never` it does not power on.
- *Diagnose:* `show cdp neighbors Gi1/0/1 detail` / `show lldp neighbors Gi1/0/1 detail` (no phone), `show power inline Gi1/0/1` (`off`, `0.0` W).
- *Fix:* `cdp enable` / `lldp transmit` and `lldp receive`; `power inline auto`.

## 12. Final Solution

ASW1 returns to the three profiles of Lab 06-06/06-07: Gi0/1 access 10 + voice 20; Gi0/2 edge trunk, native 999,
allowed 110/120/130, PortFast edge trunk and BPDU guard; Po1 (Gi1/0–1) LACP `mode active` in VLAN 100; uplink Gi0/0
allows every edge VLAN including 20. HV1's virtual switches run with STP disabled. Final files:
[ASW1.cfg](configs/final/ASW1.cfg), [DSW1.cfg](configs/final/DSW1.cfg), [HV1.sh](scripts/HV1.sh),
[DESK1.sh](scripts/DESK1.sh), [FW1.sh](scripts/FW1.sh).

## 13. Lessons Learned

- Edge-port faults hide behind "the PC works": always test every VLAN a port is supposed to carry, tagged and untagged, from the host side.
- A voice VLAN must exist, be configured with its VLAN ID (not `dot1p` unless that is the design) and be allowed on every trunk up to its gateway.
- For hypervisors, the native VLAN should be an unused VLAN and every real network should be tagged; a native-VLAN mismatch breaks only the VLAN that became native — a confusing partial outage.
- BPDU guard shutting down a hypervisor port is a symptom, not the problem. Fix the host, then recover the port.
- With appliances, use LACP `active` and check both sides: the switch can show a healthy bundle while the appliance uses only one link.

## 14. Cleanup and Reset

1. HV1: reboot, or `ip netns del vm1`, `ip netns del vm2`, `ip link del br110`, `ip link del br130`, `ip link del eth0.110`, `ip link del eth0.120`, `ip link del eth0.130`.
2. DESK1: `ip link del eth0.20`. FW1: reboot, or `ip link del bond0`, `ip link del inet0`, `sysctl -w net.ipv4.ip_forward=0`.
3. Switches: `write erase`, `delete flash:vlan.dat`, `reload` without saving; paste `configs/initial/ASW1.cfg` again to repeat the hunt.
4. GNS3: stop and delete the project, or rebuild clean with `python3 tools/gns3_lab.py build ccna/06-vlans-and-trunking/labs/ccna-lab-06-08-edge-host-fault-hunt --replace`. CML: Stop → Wipe → Delete the lab.
