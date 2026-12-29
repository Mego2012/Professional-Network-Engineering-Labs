# Lab 02-09 — Network, Endpoint, IoT/OT and Wireless Attack Detection

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-02-09-network-endpoint-attack-detection` |
| Track / Module | Security — CompTIA Security+ — [02 Threats, Vulnerabilities, and Mitigations](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation, GNS3 |
| Requirements | Ubuntu 24.04 + Suricata 7, tshark, jq, scapy (free); Kali + tcpreplay optional |
| Exam mapping | CompTIA Security+ SY0-801 — 2.3.f, 2.3.g, 2.3.h, 2.3.j, 2.3.l, 2.3.m, 2.3.o, 2.4.o, 2.5.a, 2.5.c, 2.5.e, 2.5.g |
| Validation status | Static review — the generator, **both rule files (Suricata 7.0.3)** and the tshark 4.2.2 commands were **run here** against the synthetic captures; section 10 is real output. Live replay was not run |

> **Ethics.** Captures are synthetic; replay them only onto an isolated lab segment. The only "malware" is EICAR.

## 1. Objective

- Detect network attacks (on-path ARP spoofing, rogue DHCP, DNS spoofing/poisoning, protocol downgrade, spoofing),
  remote-access exposure (RDP, VNC), infrastructure-device risks (Telnet, SSHv1), IoT (cleartext MQTT) and OT
  (unauthorised Modbus write) in a capture, with Suricata and tshark.
- Detect malware delivery and behaviour (EICAR download, worm fan-out, beacon) and credential attacks (brute force,
  password spraying).
- Analyse an 802.11 capture for an evil twin and a deauthentication flood (RF / wireless vulnerabilities).
- Correlate network alerts with endpoint events: malicious USB, living-off-the-land binaries, a hash IoC.
- Repair a rule set with six faults using Suricata's own error messages and counters.

**Success criteria (measurable):** your repaired `broken.rules` reports `12 rules successfully loaded, 0 rules failed`
and exactly **12 alerts, one for each SID 9209001–9209012**; you identify the ARP duplicate, the evil-twin BSSID and the
deauth count (50) with tshark; your correlation table links each alert source IP to an endpoint event (answer key).

## 2. Scenario

At 00:00 UTC on 21 December, the night shift at `corp.example.com` saw "a few" IDS alerts. The sensor's rule file was
edited by an engineer who has since left. You have the mirror-port capture, a capture from the wireless sensor in
the lobby, and the EDR/switch event export. Find out what really happened and fix the rules so it is caught next time.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| SENSOR | Suricata, tshark, jq, scapy | Ubuntu Server 24.04 (`apt install suricata tshark jq python3-scapy`) | Yes | 1 |
| KALI | Optional: `tcpreplay -i eth0 lan.pcap` onto the mirrored segment | Kali Linux | Yes | 0–1 |
| SW1 | Lab segment with a mirror port to SENSOR eth1 | GNS3 switch / hypervisor internal network (promiscuous) | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    KALI["KALI 10.2.10.70<br/>tcpreplay (optional)"] --- SW1(("SW1"))
    SW1 -. "mirror" .-> S1["SENSOR eth1 (no IP)<br/>Suricata 7"]
    S0["SENSOR eth0 10.2.99.50"] --- SW1
    subgraph CAP["Hosts inside lan.pcap"]
        R["PI-ROGUE 10.2.10.199"]
        C3["CL3 10.2.10.66"]
        C4["CL4 10.2.10.40"]
        C7["CL7 10.2.10.77"]
        PLC["PLC1 10.2.50.10"]
        SEN["SENS1 10.2.40.23"]
    end
```

## 5. IP Addressing Table

| Host | Address | Role in the captures |
|---|---|---|
| SENSOR | 10.2.99.50 (eth0), eth1 no IP | IDS |
| Gateway | 10.2.10.1 (MAC 00:aa:bb:00:00:01) | Authorised DHCP server and default gateway |
| PI-ROGUE | 10.2.10.199 (MAC 02:de:ad:00:00:66) | Rogue DHCP/DNS, ARP spoofer |
| CL3 | 10.2.10.66 | VNC/SSH/Telnet/Modbus source after the USB attack |
| CL4 | 10.2.10.40 | EICAR download, beacon |
| CL7 | 10.2.10.77 | SMB fan-out |
| SRV1 / WEB1 | 10.2.100.30 / 10.2.100.20 | RDP target / web login target |
| R1 / SW2 | 10.2.99.1 / 10.2.99.2 | SSHv1 banner / Telnet |
| PLC1 / SENS1 | 10.2.50.10 / 10.2.40.23 | OT controller / IoT sensor |
| DNS server (authorised) | 10.2.100.53 | `$DNS_SERVERS` |
| HMI (authorised Modbus client) | 10.2.50.5 | `$MODBUS_CLIENT` |
| Internet | 198.51.100.20, 203.0.113.50, 203.0.113.9, 203.0.113.45, 198.51.100.90 | Attackers, download, C2, broker |
| Access points | 02:00:00:aa:00:01 (real), 02:00:00:11:22:33 (evil twin) | wifi.pcap |

## 6. VLAN Table

| VLAN | Subnet | Notes |
|---|---|---|
| 10 USERS | 10.2.10.0/24 | ARP spoofing and rogue DHCP happen here |
| 40 IOT | 10.2.40.0/24 | Should reach only the internal broker |
| 50 OT | 10.2.50.0/24 | Only the HMI 10.2.50.5 may write to PLCs |
| 99 MGMT | 10.2.99.0/24 | Infrastructure management |
| 100 SERVERS | 10.2.100.0/24 | Servers |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/gen_captures.py](scripts/gen_captures.py) | Writes `lan.pcap` (239 packets) and `wifi.pcap` (56 frames) |
| [scripts/run_suricata.sh](scripts/run_suricata.sh) | Runs Suricata offline with the lab address groups and summarises `fast.log` |
| [rules/broken.rules](rules/broken.rules) | Handed-over rules with six faults — start here |
| [rules/lab.rules](rules/lab.rules) | Reference rules (compare only at the end) |
| [data/endpoint-events.csv](data/endpoint-events.csv) | EDR and switch events for correlation |
| [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md) | Instructor answer key |

## 8. Implementation Steps

1. **Generate the captures.** `python3 scripts/gen_captures.py work` and `cd work`.
2. **Get the big picture with tshark.** `tshark -r lan.pcap -q -z io,phs` (protocol hierarchy) and
   `tshark -r lan.pcap -q -z expert` — note the warning *Duplicate IP address configured (10.2.10.1)*: two MACs claim
   the gateway (ARP spoofing / on-path). Show both: `tshark -r lan.pcap -Y arp -T fields -e frame.number -e arp.src.proto_ipv4 -e arp.src.hw_mac`.
3. **Run the inherited rules.** `bash ../scripts/run_suricata.sh ../rules/broken.rules lan.pcap broken`. Read the two
   `Error: detect-parse` lines and the `rules failed` counter first — two rules never loaded.
4. **Fix the rules one at a time**, re-running after each change. For each missing alert, find the packet in tshark
   (`-Y vnc`, `-Y mbtcp`, `-Y dhcp`, `-Y "tcp.dstport==445 && tcp.flags.syn==1"`) and check direction, offsets, address
   negation, threshold tracking and SID uniqueness against what you see.
5. **Read EVE JSON.** `jq -c 'select(.event_type=="alert") | {sid:.alert.signature_id, src:.src_ip, dst:.dest_ip, app:.app_proto}' broken/eve.json`
   and `jq -c 'select(.event_type=="dns")' broken/eve.json` for the spoofed answer (203.0.113.99, TTL 86400).
6. **Hash IoC.** `tshark -r lan.pcap --export-objects http,objs` then `sha256sum objs/update.exe`; compare with the AV
   line in `data/endpoint-events.csv`.
7. **Wireless.** `tshark -r wifi.pcap -Y "wlan.fc.type_subtype == 0x0008" -T fields -e wlan.bssid -e wlan.ssid -e wlan.fixed.capabilities.privacy | sort | uniq -c`
   (the SSID prints as hex `434f52502d57494649` = "CORP-WIFI") and count deauthentication frames with
   `-Y "wlan.fc.type_subtype == 0x000c"`. Explain the attack: the deauth flood disconnects clients from the real AP so
   they reconnect to the open evil twin. Bluetooth and NFC attacks are short-range RF too — list how you would collect
   evidence for them (a Bluetooth scanner/WIPS with BLE support, physical inspection of readers).
8. **Correlate.** Using `data/endpoint-events.csv`, map every alert source to a host and an endpoint event. Name the
   vector chain on CL3: malicious USB → hidden PowerShell → scans and remote-access/OT connections.
9. **Validate.** Your fixed file must meet the success criteria; then `diff rules/broken.rules rules/lab.rules`.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Rules load | `run_suricata.sh` line "rules loaded" | `12 rules successfully loaded, 0 rules failed` |
| One alert per SID | summary table | 12 lines, SIDs 9209001–9209012, count 1 each |
| ARP spoofing | `tshark -r lan.pcap -q -z expert` | `Duplicate IP address configured (10.2.10.1)` |
| Evil twin | beacon command in Task 7 | BSSID 02:00:00:11:22:33 with privacy `False` |
| Deauth flood | `tshark -r wifi.pcap -Y "wlan.fc.type_subtype == 0x000c" \| wc -l` | 50 |
| Hash | `sha256sum objs/update.exe` | `275a021bbfb6489e54d471899f7db9d1663fc695ec2fe2a2c4538aabf651fd0f` |

## 10. Expected Output

Real output from this repository's runs. Threshold rules report whichever packet crossed the threshold, and Suricata
uses several worker threads, so the **source port** in lines 9209003/9209009/9209011/9209012 changes between runs.

```text
$ bash run_suricata.sh ../rules/broken.rules lan.pcap broken
Error: detect-parse: rule 9209010 mixes keywords with conflicting directions
Error: detect-parse: Duplicate signature "alert http $HOME_NET any -> $EXTERNAL_NET any (msg:"LAB beacon user agent (C2-
rules loaded: 10 rules successfully loaded, 2 rules failed
alerts: 6
      1 9209002  10.2.10.199:53 -> 10.2.10.40:40053  LAB DNS answer for corp domain from unauthorised resolver (spoofing/poisoning)
      1 9209003  198.51.100.20:41023 -> 10.2.100.30:3389  LAB RDP brute force - many connection attempts from one source
      1 9209005  10.2.99.1:22 -> 10.2.10.66:42002  LAB SSH protocol 1 offered by server (downgrade risk)
      1 9209006  10.2.10.66:42003 -> 10.2.99.2:23  LAB Telnet to infrastructure management address
      1 9209008  10.2.40.23:42005 -> 198.51.100.90:1883  LAB cleartext MQTT from IoT device to Internet broker
      1 9209011  203.0.113.50:44007 -> 10.2.100.20:80  LAB web login password spraying

$ bash run_suricata.sh ../rules/lab.rules lan.pcap good
rules loaded: 12 rules successfully loaded, 0 rules failed
alerts: 12
      1 9209001  10.2.10.199:67 -> 255.255.255.255:68  LAB rogue DHCP server offer (not the authorised server)
      1 9209002  10.2.10.199:53 -> 10.2.10.40:40053  LAB DNS answer for corp domain from unauthorised resolver (spoofing/poisoning)
      1 9209003  198.51.100.20:41020 -> 10.2.100.30:3389  LAB RDP brute force - many connection attempts from one source
      1 9209004  10.2.10.31:5900 -> 10.2.10.66:42001  LAB VNC server banner (remote access exposure)
      1 9209005  10.2.99.1:22 -> 10.2.10.66:42002  LAB SSH protocol 1 offered by server (downgrade risk)
      1 9209006  10.2.10.66:42003 -> 10.2.99.2:23  LAB Telnet to infrastructure management address
      1 9209007  10.2.10.66:42004 -> 10.2.50.10:502  LAB Modbus write single coil from unauthorised client (OT)
      1 9209008  10.2.40.23:42005 -> 198.51.100.90:1883  LAB cleartext MQTT from IoT device to Internet broker
      1 9209009  10.2.10.77:43030 -> 10.2.10.130:445  LAB SMB fan-out from one host (worm-like propagation)
      1 9209010  203.0.113.9:80 -> 10.2.10.40:42006  LAB EICAR test file delivered over HTTP
      1 9209011  203.0.113.50:44008 -> 10.2.100.20:80  LAB web login password spraying
      1 9209012  10.2.10.40:45000 -> 203.0.113.45:80  LAB beacon user agent (C2-like)

$ tshark -r lan.pcap -Y arp -T fields -e frame.number -e arp.src.proto_ipv4 -e arp.src.hw_mac -e _ws.expert.message
1	10.2.10.1	00:aa:bb:00:00:01	
2	10.2.10.1	02:de:ad:00:00:66	Duplicate IP address configured (10.2.10.1)

$ tshark -r wifi.pcap -Y "wlan.fc.type_subtype == 0x0008" -T fields -e wlan.bssid -e wlan.ssid -e wlan.fixed.capabilities.privacy | sort | uniq -c
      3 02:00:00:11:22:33	434f52502d57494649	False
      3 02:00:00:aa:00:01	434f52502d57494649	True
$ tshark -r wifi.pcap -Y "wlan.fc.type_subtype == 0x000c" | wc -l
50
$ sha256sum objs/update.exe
275a021bbfb6489e54d471899f7db9d1663fc695ec2fe2a2c4538aabf651fd0f  objs/update.exe
```

## 11. Troubleshooting Scenarios

The six faults in `rules/broken.rules` are the main exercise ([answer key](answer-key/ANSWER-KEY.md)). Two more:

**Fault A — zero alerts and no errors.** Run with `--set vars.address-groups.HOME_NET="[10.3.0.0/16]"` (edit the
script). *Symptom:* rules load, 0 alerts. *Root cause:* every rule references `$HOME_NET`; with the wrong value nothing
matches. *Fix:* check the effective variables (`suricata --dump-config | grep -i home_net`).

**Fault B — checksum offload.** Remove `-k none` and replay a capture taken on a host with checksum offload. *Symptom:*
far fewer alerts; `stats.log` shows invalid checksums. *Root cause:* Suricata drops packets with bad checksums before
stream reassembly. *Fix:* `-k none` for offline captures from offloading NICs, or disable offload on the capture NIC.

## 12. Final Solution

`rules/lab.rules` is the reference rule set; its output is in section 10. The answer key holds the fault table and the
network-to-endpoint correlation.

## 13. Lessons Learned

- **Always read the engine's start-up errors and the "rules failed" counter**: two rules never ran and the sensor still
  started.
- **Direction, offsets, negation and threshold tracking** are the usual reasons a correct-looking rule never fires.
- Network detection tells you *what crossed the wire*; endpoint data tells you *which process and which device* — you
  need both, joined by IP, time and hash.
- IoT/OT protocols and Wi-Fi management frames are unauthenticated by design; segmentation, WPA3/802.11w (protected
  management frames) and WIPS are the controls.
- > **ملاحظة:** هجوم Deauthentication يفصل المستخدمين عن نقطة الوصول الحقيقية ليتصلوا بالتوأم الشرير؛ إطارات الإدارة المحمية (802.11w) تمنع ذلك.

## 14. Cleanup and Reset

- `rm -rf work/` (captures, Suricata logs, exported objects including the EICAR file).
- Restore the inherited rules with `git checkout -- rules/broken.rules`.
- If you replayed traffic, stop tcpreplay, disable the mirror session on SW1 and revert KALI and SENSOR to their checkpoints.
