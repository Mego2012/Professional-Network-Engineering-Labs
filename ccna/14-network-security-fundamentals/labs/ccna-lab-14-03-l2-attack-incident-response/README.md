# Lab 14-03 — Layer 2 Security Incident: Rogue DHCP and ARP Spoofing Response

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-14-03-l2-attack-incident-response` |
| Track / Module | CCNA — [14 Network Security Fundamentals](../../README.md) |
| Level | 3 Advanced — incident handling, evidence collection and failure-aware hardening |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9, IOSvL2 15.2, Ubuntu/Alpine Linux hosts (free); 5 nodes, fits CML-Free (IOL substitution) — see section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 5.1, 5.7, 4.6, 2.1 |
| Validation status | Static review — not executed on an emulator |

> **Ethics and safety:** the attack tools in this lab are used only on an isolated emulator network that you own.
> Running rogue DHCP or ARP spoofing on a production or third-party network is illegal in most countries.

## 1. Objective

- Handle a live Layer 2 attack with a structured incident process: **triage → evidence → containment →
  eradication/hardening → recovery → report**.
- Recognise the indicators of a rogue DHCP server and of ARP spoofing from both the client and the network side.
- Preserve evidence **before** changing anything: timestamped show output saved to flash with a hash, a SPAN packet
  capture, MAC and port mapping of the offending device.
- Contain the attacker at the access port without destroying evidence.
- Fix the as-found gaps (snooping on the wrong VLAN, no DAI, unprotected port) and handle the side effects that
  hardening causes: untrusted uplink, DHCP option 82 and DAI drops.
- Write a short post-incident report with root cause and preventive actions.

## 2. Scenario

Monday 09:10. The help desk receives calls from VLAN 10: "the Internet is slow", "certificate warnings on every
site". A user reads out `ip route`: the default gateway is **10.0.10.254**, not 10.0.10.1. The switch SW1 was
"hardened" last year from a template — but nobody checked the template.

You are the on-call network engineer. In this lab the attacker is already active when you start: ATTACKER (plugged
into the meeting-room port Gi0/2) runs a rogue DHCP server that hands out itself as the gateway, and spoofs ARP so
that R1 sends PC1's traffic to it as well. You have console access to R1 and SW1 and a spare analyst machine on Gi0/3.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1 | Gateway, legitimate DHCP server (VLAN 10), MGMT VLAN 99 | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| SW1 | Access switch | Cisco IOSvL2 15.2 (CML-Free: IOL-L2) | 1 |
| PC1 | Victim (DHCP client) | Alpine or Ubuntu Linux | 1 |
| ATTACKER | Rogue DHCP + ARP spoofer | Ubuntu with `dnsmasq` and `dsniff` (`arpspoof`) | 1 |
| ANALYST | Evidence capture on the SPAN port | Ubuntu with `tcpdump` / `tshark` | 1 |

> **Requirements and licensing:** IOSv/IOSvL2 are Cisco CML reference platform images (CML Personal/Enterprise; GNS3
> and EVE-NG need a legally obtained copy); CML-Free substitutes IOL-XE/IOL-L2 and the 5 nodes fit its limit. All Linux
> tools are free. **SPAN caveat:** not every virtual switch image forwards SPAN copies. If ANALYST captures nothing although
> `show monitor session 1` is correct, capture on the SW1–PC1 and SW1–ATTACKER links with the emulator's built-in packet
> capture (GNS3: right-click link → *Start capture*; CML: link → *Packet capture*) — the evidence steps stay the same.
> Packet Tracer cannot run the attack tools; it is not suitable for this lab.

## 4. Topology

```mermaid
flowchart TB
    R1["R1<br/>Gi0/0.10 10.0.10.1 (DHCP server)<br/>Gi0/0.99 10.0.99.1"] == "Gi0/0 — trunk 10,99 native 999 — Gi0/0" === SW1["SW1<br/>Vlan99 10.0.99.2"]
    SW1 -- "Gi0/1 VLAN 10" --- PC1["PC1 victim<br/>DHCP client"]
    SW1 -- "Gi0/2 VLAN 10 (meeting room)<br/>final: VLAN 666, shutdown" --- ATT["ATTACKER<br/>10.0.10.254<br/>rogue DHCP + arpspoof"]
    SW1 -. "Gi0/3 SPAN destination<br/>(source Gi0/1-2 both)" .- AN["ANALYST<br/>tcpdump"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi0/0.10 | 10.0.10.1/24 | USERS gateway; DHCP pool .50–.199 (.1–.49 and .200–.254 excluded) |
| R1 | Gi0/0.99 | 10.0.99.1/24 | MGMT |
| SW1 | Vlan99 | 10.0.99.2/24, GW 10.0.99.1 | Management SVI |
| PC1 | eth0 | DHCP — legitimate: 10.0.10.50–199, GW .1 | Victim |
| ATTACKER | eth0 | 10.0.10.254/24 (static) | Rogue DHCP range 10.0.10.200–250, GW option = 10.0.10.254 |
| ANALYST | eth0 | none (capture only) | SPAN destination |

A lease in .200–.250 or a gateway of .254 is, by design, an immediate indicator of compromise.

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | Gi0/1; Gi0/2 (initial only) |
| 20 | OLD-VOICE | — | — | none (stale template VLAN in the initial config) |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | SVI |
| 666 | BLACKHOLE | — | — | Gi0/2 (final, shutdown), Gi0/3 (SPAN destination), Gi1/0–3 |
| 999 | NATIVE-UNUSED | — | — | Native VLAN on the trunk |

## 7. Configuration Files

| Device | Start (as found) | Final (post-incident) |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) (unchanged) |
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Build the incident state with `python3 tools/gns3_lab.py build <lab-dir> --server <url> --start --push-configs --configs initial`,
then start the attack (Task 0). Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 0 — Start the incident (instructor or learner, before the clock starts).** On ATTACKER:

```bash
sudo ip addr add 10.0.10.254/24 dev eth0 && sudo ip link set eth0 up
sudo sysctl -w net.ipv4.ip_forward=1                          # forward intercepted traffic (stealthy MITM)
sudo dnsmasq --no-daemon --interface=eth0 --bind-interfaces --port=0 \
     --dhcp-range=10.0.10.200,10.0.10.250,255.255.255.0,5m \
     --dhcp-option=3,10.0.10.254 --dhcp-authoritative &       # rogue DHCP, gateway = attacker
sudo arpspoof -i eth0 -t 10.0.10.1 10.0.10.50 &               # tell R1 that PC1's address is at the attacker's MAC
```

Adjust `10.0.10.50` to the address PC1 had before the attack. On PC1 renew the lease a few times
(`udhcpc -i eth0 -n` on Alpine, `sudo dhclient -r eth0 && sudo dhclient eth0` on Ubuntu) until it gets a .2xx address.

**Task 1 — Triage (≤ 10 minutes).** Confirm the report and scope it; change nothing yet.

| Where | Command | Indicator |
|---|---|---|
| PC1 | `ip route`, `ip addr`, `ip neigh` | Default via 10.0.10.254; lease in .200–.250 |
| R1 | `show ip dhcp binding` | PC1's MAC has **no** current binding (someone else answered) |
| R1 | `show ip arp 10.0.10.50` | PC1's IP mapped to a MAC that is **not** PC1's |
| SW1 | `show mac address-table address <that MAC>` | The MAC lives on **Gi0/2** (meeting room) |
| SW1 | `show ip dhcp snooping` | Snooping enabled — but only for VLAN 20 |

Write down the incident ID (INC-2026-001), the time from `show clock` and the scope (VLAN 10, one access port).

**Task 2 — Preserve evidence before containment.** Containment changes state (MAC table, ARP cache, leases), so collect first.

```text
SW1# terminal length 0
SW1# show clock | redirect flash:inc001-sw1-clock.txt
SW1# show mac address-table | redirect flash:inc001-sw1-mac.txt
SW1# show interfaces GigabitEthernet0/2 | redirect flash:inc001-sw1-gi02.txt
SW1# show logging | redirect flash:inc001-sw1-log.txt
SW1# show running-config | redirect flash:inc001-sw1-run.txt
SW1# verify /md5 flash:inc001-sw1-mac.txt
R1#  show ip arp | redirect flash:inc001-r1-arp.txt
R1#  show ip dhcp binding | redirect flash:inc001-r1-dhcp.txt
R1#  verify /md5 flash:inc001-r1-arp.txt
```

`flash:` is the name on physical Catalyst/ISR devices; IOSv and IOSvL2 expose their writable file system as `flash0:`
(check with `show file systems`) — substitute it in the commands above.

Record each MD5 value in your incident notes; it lets you prove later that the files were not altered.
Then configure SPAN and capture on ANALYST:

```text
SW1(config)# monitor session 1 source interface GigabitEthernet0/1 - 2 both
SW1(config)# monitor session 1 destination interface GigabitEthernet0/3
```

```bash
sudo mkdir -p /evidence && sudo tcpdump -ni eth0 -e 'arp or port 67 or port 68' -w /evidence/inc001.pcap
# renew the lease on PC1 once, wait 60 s, stop tcpdump with Ctrl+C
sha256sum /evidence/inc001.pcap | sudo tee /evidence/inc001.pcap.sha256
tshark -r /evidence/inc001.pcap -Y 'dhcp.option.dhcp == 2' -T fields -e eth.src -e dhcp.option.router   # who sent OFFERs
```

Expected evidence: DHCP OFFERs from **two** MAC addresses (R1 and ATTACKER), and a stream of unsolicited ARP replies
from the ATTACKER MAC claiming 10.0.10.50.

**Task 3 — Contain.** Isolate the port, keep the device powered on (its disk and memory are evidence for the security team):

```text
interface GigabitEthernet0/2
 description QUARANTINED INC-2026-001 - rogue device MAC recorded, do not enable
 switchport access vlan 666
 shutdown
```

Verify the rogue MAC has aged out of VLAN 10 (`show mac address-table vlan 10`).

**Task 4 — Eradicate the gaps (harden SW1).** Apply the snooping and DAI configuration from the final config in this order,
verifying DHCP for PC1 after each step — this is where the side effects in section 11 appear:

1. `no ip dhcp snooping vlan 20`, `ip dhcp snooping vlan 10`
2. `ip dhcp snooping trust` on the trunk Gi0/0
3. `no ip dhcp snooping information option` (R1 is a local DHCP server, not behind a relay)
4. Renew PC1 and check `show ip dhcp snooping binding` — the binding table must exist **before** DAI
5. `ip arp inspection vlan 10`, `ip arp inspection trust` on Gi0/0, `ip arp inspection validate src-mac dst-mac ip`
6. Port security, snooping/DAI rate limits and BPDU guard on access ports; `errdisable recovery` causes

**Task 5 — Controlled re-test.** Prove the controls work against the same attack: temporarily set Gi0/2 back to VLAN 10,
`no shutdown`, let ATTACKER run again for 60 s, then quarantine the port again.

**Task 6 — Recover the users.** On R1 `clear ip arp 10.0.10.50` (or `clear arp-cache`); on PC1 release and renew;
confirm the gateway is 10.0.10.1 and the lease comes from R1 (`show ip dhcp binding`).

**Task 7 — Post-incident report** (half a page): timeline, indicators, evidence list with hashes, containment action and
time, root cause (snooping scoped to the wrong VLAN, no DAI, unprotected meeting-room port, unreviewed template), fixes,
and preventive actions (802.1X on meeting-room ports — Lab 14-02, template review, alerting on `%DHCP_SNOOPING` and
`%SW_DAI` messages via syslog — Module 15).

## 9. Verification

| # | Check | Expected | Proves |
|---|---|---|---|
| 1 | Evidence files on flash: `dir flash: \| include inc001` | All files present; MD5 recorded | Evidence preserved |
| 2 | `/evidence/inc001.pcap` + `.sha256` on ANALYST | Two OFFER sources, gratuitous ARP flood | Attack documented |
| 3 | `show interfaces status \| include Gi0/2` | `disabled` in VLAN 666 | Containment |
| 4 | `show ip dhcp snooping` | VLAN 10 operational; Gi0/0 trusted; option 82 disabled | Eradication |
| 5 | `show ip dhcp snooping binding` | PC1 MAC, IP, VLAN 10, Gi0/1 | Binding table |
| 6 | Re-test: `show ip dhcp snooping statistics` | Packets dropped from untrusted ports | Rogue DHCP blocked |
| 7 | Re-test: `show ip arp inspection statistics vlan 10` and `show logging \| include DAI` | ARP drops from Gi0/2 | ARP spoofing blocked |
| 8 | PC1 `ip route`; R1 `show ip arp 10.0.10.x` | GW 10.0.10.1; correct MAC | Recovery |

## 10. Expected Output

Representative output during the incident (before containment):

```text
R1# show ip arp 10.0.10.50
Protocol  Address          Age (min)  Hardware Addr   Type   Interface
Internet  10.0.10.50              0   5254.00ab.cdef  ARPA   GigabitEthernet0/0.10

SW1# show mac address-table address 5254.00ab.cdef
          Mac Address Table
-------------------------------------------
Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
  10    5254.00ab.cdef    DYNAMIC     Gi0/2
```

Representative output after hardening and the controlled re-test:

```text
SW1# show ip dhcp snooping
Switch DHCP snooping is enabled
DHCP snooping is configured on following VLANs:
10
DHCP snooping is operational on following VLANs:
10
Insertion of option 82 is disabled
Interface                  Trusted    Allow option    Rate limit (pps)
-----------------------    -------    ------------    ----------------
GigabitEthernet0/0         yes        yes             unlimited
GigabitEthernet0/1         no         no              15
GigabitEthernet0/2         no         no              15

SW1# show ip dhcp snooping binding
MacAddress          IpAddress        Lease(sec)  Type           VLAN  Interface
------------------  ---------------  ----------  -------------  ----  --------------------
52:54:00:12:34:56   10.0.10.50       14381       dhcp-snooping   10    GigabitEthernet0/1

SW1# show logging | include DAI|DHCP_SNOOP
%DHCP_SNOOPING-5-DHCP_SNOOPING_UNTRUSTED_PORT: DHCP_SNOOPING drop message on untrusted port, message type: DHCPOFFER, MAC sa: 5254.00ab.cdef
%SW_DAI-4-DHCP_SNOOPING_DENY: 1 Invalid ARPs (Res) on Gi0/2, vlan 10.([5254.00ab.cdef/10.0.10.50/5254.0001.0001/10.0.10.1/09:42:11 UTC Mon Dec 7 2026])
```

## 11. Troubleshooting Scenarios

**Fault A — Every client loses DHCP when snooping is enabled for VLAN 10**

- *Trigger:* Task 4 step 1 without step 2.
- *Symptoms:* PC1 gets no address at all — not even the legitimate one.
- *Diagnose:* `show ip dhcp snooping` lists Gi0/0 as untrusted; `show ip dhcp snooping statistics` counts drops;
  the log shows `DHCP_SNOOPING_UNTRUSTED_PORT ... DHCPOFFER` with **R1's** MAC.
- *Root cause:* snooping drops server messages (OFFER/ACK) on untrusted ports; the uplink to the real server was never trusted.
- *Fix:* `ip dhcp snooping trust` on Gi0/0 (and on any uplink toward a legitimate server or relay).

**Fault B — Still no DHCP after trusting the uplink (option 82)**

- *Trigger:* leave the default `ip dhcp snooping information option` in place.
- *Symptoms:* DISCOVERs reach R1 but no OFFER comes back. `show ip dhcp binding` stays empty.
- *Diagnose:* R1 `debug ip dhcp server packet` shows the request arriving with relay agent information but `giaddr` 0.0.0.0
  and the server discarding it (the exact text varies by release; look for "inconsistent relay information").
- *Root cause:* SW1 inserts option 82 without being a relay; IOS DHCP servers drop such packets by default.
- *Fix (choose one):* `no ip dhcp snooping information option` on SW1 (used here), or `ip dhcp relay information trust-all`
  on R1 when option 82 is wanted.

**Fault C — DAI drops a legitimate host**

- *Trigger:* enable DAI before PC1 has renewed its lease, or give a host a static address.
- *Symptoms:* PC1 can reach nothing; `%SW_DAI-4-DHCP_SNOOPING_DENY` logs PC1's own MAC/IP.
- *Root cause:* DAI validates ARP against the snooping binding table; a host without a binding (static IP or lease obtained
  before snooping was on) is treated as a spoofer.
- *Fix:* renew the lease, or for static hosts add an ARP ACL with `ip arp inspection filter` (Lab 14-01) or a static
  `ip source binding <mac> vlan 10 <ip> interface Gi0/x`.

**Fault D — SPAN capture is empty**

- *Symptoms:* tcpdump on ANALYST shows nothing.
- *Diagnose:* `show monitor session 1` — check source ports and direction (`both`), the destination, and that the
  destination is not also listed as a source. Check the ANALYST interface is up (`ip link set eth0 up`, promiscuous mode is
  enabled by tcpdump).
- *Root cause / fix:* wrong session settings, or the virtual switch image does not replicate SPAN traffic — use the
  emulator link capture described in section 3.

## 12. Final Solution

| Gap (as found) | Fix (final) |
|---|---|
| Snooping enabled for VLAN 20 only | `ip dhcp snooping vlan 10`; uplink trusted; option 82 insertion disabled |
| No DAI | `ip arp inspection vlan 10` with `validate src-mac dst-mac ip`, uplink trusted, rate limits on access ports |
| Meeting-room port unprotected | Port security, BPDU guard, rate limits; currently quarantined in VLAN 666 and shut down |
| No capture capability | SPAN session 1 to Gi0/3 kept for future incidents |

Configs: [R1](configs/final/R1.cfg) · [SW1 initial](configs/initial/SW1.cfg) · [SW1 final](configs/final/SW1.cfg).

## 13. Lessons Learned

- Evidence first, then containment: clearing ARP or shutting the port erases the very state that proves what happened.
- Hash evidence files immediately and record the hash in the ticket.
- A feature that is "enabled" is not necessarily **operational** for the right VLAN — always read `show ip dhcp snooping`.
- DHCP snooping protects DHCP and builds the binding table; DAI depends on that table — order matters.
- Expect hardening side effects (uplink trust, option 82, static hosts) and verify user service after each step.
- Contain at the edge with the smallest blast radius (one port), and keep the attacker device for forensics.

### References

- Cisco Catalyst 2960-X Security Configuration Guide — DHCP snooping and DAI: <https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst2960x/software/15-2_7_e/configuration_guide/b_1527e_consolidated_2960x_cg.html>
- NIST SP 800-61 Rev. 2 — Computer Security Incident Handling Guide: <https://csrc.nist.gov/pubs/sp/800/61/r2/final>
- RFC 3046 — DHCP Relay Agent Information Option (option 82): <https://www.rfc-editor.org/rfc/rfc3046>

## 14. Cleanup and Reset

1. **Stop the attack:** on ATTACKER kill `dnsmasq` and `arpspoof` (`sudo pkill dnsmasq; sudo pkill arpspoof`) and set
   `sudo sysctl -w net.ipv4.ip_forward=0`. Power the VM off or delete it — never reuse it on another network.
2. **Evidence:** copy `/evidence/` and the flash files out if you want to keep them (`copy flash:inc001-sw1-mac.txt tftp:`),
   then delete them: `delete /force flash:inc001-*` on R1 and SW1 and `sudo rm -rf /evidence` on ANALYST.
3. **Switch state:** `no monitor session 1`, `clear ip dhcp snooping binding *`, `clear port-security sticky` (where supported);
   on R1 `clear ip dhcp binding *` and `clear arp-cache`.
4. **Repeat the exercise:** `write erase` (+ `delete flash:vlan.dat` on SW1), reload, then rebuild or push the as-found state
   with `python3 tools/gns3_lab.py push <lab-dir> --server <url> --configs initial`.
5. **Emulator project:** delete the GNS3 project (GUI or the launcher's **Delete** button) or stop, wipe and delete the CML lab.
