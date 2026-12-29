# Lab 04-03 — Firewall Types, Taps vs Inline, and Full PCAP vs NetFlow

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-04-03-firewall-types-taps-and-flow-data` |
| Track / Module | Security — CCNA Cybersecurity — [04 Network Intrusion Analysis](../../README.md) |
| Level | 1 Fundamentals — how each inspection technology and each data type behaves on the same traffic |
| Difficulty | Intermediate |
| Estimated time | 180 minutes (offline part 60, live part 120) |
| Platforms | GNS3 or EVE-NG (5 QEMU nodes), or VirtualBox with internal networks |
| Requirements | Ubuntu Server 24.04 (nftables, tc, softflowd, suricata, nfdump), nginx, Kali or Ubuntu, Python 3 + scapy — all free |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 4.1 (b, c, f), 4.3, 4.4, 4.5 |
| Validation status | Static review, partly executed. **Executed while writing:** `gen_edge_pcap.py`, `fw_simulator.py`, Suricata 7.0.3 offline with `configs/edge.rules` (two-way and one-way captures), softflowd + nfdump 1.7.3, `nft -c` on the three rule sets (stateless and stateful parsed; the inline file parsed but the build container has no NFQUEUE kernel module, so its check succeeded only with `queue` replaced by `accept`), `shellcheck` on `span-mirror.sh`. The live GNS3/EVE-NG part was not run; its outputs are representative. |

> **Ethics:** the ACK scan, spoofed DNS reply and path-traversal request are generated offline by scapy or, in the
> live part, sent only from OUT1 to your own lab VMs on an isolated network.

## 1. Objective

- Compare a **stateless packet filter**, a **stateful firewall** and **deep packet inspection** on identical traffic
  and explain every difference (4.3).
- Explain why **network application control** must look at payload, not ports, and recognise its events (4.1.c).
- Read **firewall** drop logs and **NetFlow** records and say what each source can prove (4.1.b, 4.1.f).
- Build a **software SPAN** (tap-like copy) and an **inline IPS**, and demonstrate latency/blocking, **fail-open** and
  **fail-closed**, and the one-direction SPAN pitfall (4.4).
- Answer the same investigation questions from a **full packet capture** and from **NetFlow** and state which data
  type can answer each (4.5).

## 2. Scenario

*Corp Example* is replacing an old router ACL at its Internet edge. The network team proposes "the same rules on a
stateful firewall", the security team wants an IPS "inline, blocking", and the operations team only wants to keep
NetFlow because PCAP storage is expensive. You are asked to show — with evidence, not opinions — what each option
lets through, what it records and what it costs.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| FW1 | Linux router/firewall: nftables, tc mirror, softflowd exporter, Suricata NFQUEUE | Ubuntu Server 24.04, 2 vCPU / 2 GB, 5 NICs | 1 |
| SENSOR1 | Passive Suricata on the mirror port, nfcapd collector, tshark | Ubuntu Server 24.04, 2 vCPU / 4 GB, 2 NICs | 1 |
| PC1 | Inside user | Ubuntu Desktop 24.04 (or Alpine with curl, openssh-client) | 1 |
| WEB1 | Published web server | Ubuntu Server 24.04 + nginx | 1 |
| OUT1 | Internet host (nginx on 80, sshd on 443) and lab attacker (scapy, curl) | Kali Linux or Ubuntu | 1 |

## 4. Topology

```mermaid
flowchart LR
    OUT1["OUT1<br/>203.0.113.66"] -- "eth0 203.0.113.1/24" --- FW1["FW1<br/>nftables · tc mirred<br/>softflowd · suricata -q 0"]
    FW1 -- "eth1 10.0.10.1/24" --- PC1["PC1 10.0.10.21"]
    FW1 -- "eth2 10.0.50.1/24" --- WEB1["WEB1 10.0.50.10<br/>nginx"]
    FW1 -- "eth3 10.0.99.1/24<br/>mgmt + NetFlow UDP 2055" --- S0["SENSOR1 eth0<br/>10.0.99.10"]
    FW1 -. "eth4 mirror copy (SPAN)" .-> S1["SENSOR1 eth1<br/>no IP, promiscuous"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| FW1 | eth0 | 203.0.113.1/24 | Outside |
| FW1 | eth1 | 10.0.10.1/24 | Users |
| FW1 | eth2 | 10.0.50.1/24 | Servers |
| FW1 | eth3 | 10.0.99.1/24 | Management / NetFlow export |
| FW1 | eth4 | — | Mirror destination |
| SENSOR1 | eth0 / eth1 | 10.0.99.10/24 / — | Collector / capture port |
| PC1 | eth0 | 10.0.10.21/24, gw .1 | User |
| WEB1 | eth0 | 10.0.50.10/24, gw .1 | Web server |
| OUT1 | eth0 | 203.0.113.66/24, gw .1 | Internet host / attacker |

In the offline capture, extra "Internet" addresses appear (198.51.100.40, .80, .99, 192.0.2.53); in the live lab
OUT1 plays all of them.

## 6. VLAN Table

Not applicable — each segment is a separate routed interface on FW1. (802.1Q on a SPAN port is covered in Lab 04-06.)

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/gen_edge_pcap.py](scripts/gen_edge_pcap.py) | Builds `edge.pcap`: test cases T1–T7 (52 frames) |
| [scripts/labpcap.py](scripts/labpcap.py) | Helper library for the generator |
| [scripts/fw_simulator.py](scripts/fw_simulator.py) | Replays a PCAP through stateless, stateful and DPI models with per-packet reasons |
| [configs/nftables-stateless.conf](configs/nftables-stateless.conf) | FW1 stateless rule set (ACL logic incl. "established" and "source port 53") |
| [configs/nftables-stateful.conf](configs/nftables-stateful.conf) | FW1 stateful rule set (`ct state`) — final config |
| [configs/nftables-inline-ips.conf](configs/nftables-inline-ips.conf) | Stateful + `queue num 0 bypass` to Suricata (inline IPS, fail-open) |
| [configs/edge.rules](configs/edge.rules) | Suricata rules: path traversal (DPI) and SSH on a non-SSH port (application control) |
| [scripts/span-mirror.sh](scripts/span-mirror.sh) | Software SPAN on FW1 with `tc ... action mirred` |

## 8. Implementation Steps

### Part A — offline comparison (any Ubuntu VM)

**Task 1 — Generate and replay.**

```bash
~/cbr-venv/bin/python gen_edge_pcap.py -o edge.pcap
~/cbr-venv/bin/python fw_simulator.py edge.pcap
~/cbr-venv/bin/python fw_simulator.py edge.pcap -v | less     # reason for every decision
```

For each test case write *which engine is right and why*:

- **T3 ACK scan** passes the stateless filter: ACE 2 ("established") only tests whether the ACK/RST bit is set in
  that packet. The stateful engine drops it as INVALID — no SYN ever created a table entry.
- **T4 spoofed DNS reply** passes ACE 3 ("source port 53"); the stateful engine finds no outgoing query.
- **T5** and **T6** use an allowed port and a valid handshake, so both header-based engines pass them. Only DPI reads
  the payload: a path traversal in the URI (IPS signature) and an SSH banner where HTTP was expected (application
  control).

**Task 2 — The same traffic through a real DPI engine (Suricata).**

```bash
mkdir -p ids && suricata -r edge.pcap -S edge.rules -l ids -k none --set vars.address-groups.HOME_NET="[10.0.0.0/8]"
jq -r 'select(.event_type=="alert") | [.src_ip,.src_port,.dest_ip,.dest_port,(.app_proto//"-"),.alert.signature] | @tsv' ids/eve.json
jq -r 'select(.event_type=="flow") | [.src_ip,.dest_ip,.dest_port,(.app_proto//"-")] | @tsv' ids/eve.json | sort -u
```

Rule 9003002 uses `alert ssh` with destination port `![22]`: Suricata's protocol detection decided "this is SSH"
from the bytes, which is exactly what NGFW App-ID / Cisco NBAR2 do (4.1.c).

**Task 3 — Full PCAP vs NetFlow (4.5).**

```bash
mkdir -p flows && nfcapd -p 2055 -w ./flows -D -P $PWD/nfcapd.pid
softflowd -r edge.pcap -n 127.0.0.1:2055 -v 9 && sleep 2 && kill "$(cat nfcapd.pid)"
nfdump -R flows -o "fmt:%ts %pr %sap -> %dap %flg %pkt %byt" -O tstart
```

Answer each question twice — once with tshark on `edge.pcap`, once with `nfdump` — and mark which data can answer it:

| Question | PCAP | NetFlow |
|---|---|---|
| Which external hosts talked to 10.0.10.21? | `tshark -q -z conv,ip` | `nfdump -R flows 'host 10.0.10.21'` |
| Was there a scan, and of which ports? | SYN/ACK patterns | Yes — many 1-packet flows, flags `A` only |
| Which URL did 203.0.113.66 request? | `tshark -Y http.request -T fields -e http.request.uri` | **No** |
| Is T5 different from the normal T1 web visit? | Yes — the URI | **No** — both 6 packets / ~400 bytes |
| Which protocol ran on 10.0.10.21:51300 → :80? | SSH banner in payload | **No** — looks like web |
| How many bytes left the network in total? | Yes (sum frames) | Yes, cheaply, for months of history |

### Part B — live lab (GNS3 / EVE-NG)

**Task 4 — Build FW1.**

```bash
# FW1
sudo sysctl -w net.ipv4.ip_forward=1
sudo nft -f nftables-stateless.conf && sudo nft list ruleset
# WEB1: sudo apt install -y nginx     OUT1: sudo apt install -y nginx openssh-server; set "Port 443" in sshd_config
```

From OUT1 test T1 (`curl http://10.0.50.10/`), then send lone ACKs and a fake DNS reply with scapy
(`send(IP(dst="10.0.10.21")/TCP(dport=445,flags="A"))`, `send(IP(dst="10.0.10.21")/UDP(sport=53,dport=51999)/b"x")`)
while `sudo tcpdump -ni eth1` runs on FW1: they are **forwarded** to the inside. Load `nftables-stateful.conf` and
repeat: they are dropped, and `journalctl -k | grep FW1-INVALID` shows the log entries — firewall events (4.1.b).

**Task 5 — Passive monitoring with a software SPAN (4.4).**

```bash
# FW1: copy everything on the user interface to eth4
sudo ./span-mirror.sh add eth1 eth4 both
# SENSOR1: passive IDS on the copy, and NetFlow from FW1
sudo ip link set eth1 up promisc on
sudo suricata -i eth1 -S edge.rules --set vars.address-groups.HOME_NET="[10.0.0.0/8]" -l /var/log/suricata -D
sudo nfcapd -p 2055 -w /var/cache/nfdump -D
# FW1: export flows to SENSOR1
sudo softflowd -i eth1 -n 10.0.99.10:2055 -v 9 -t maxlife=60
```

From PC1 run `ssh -p 443 user@203.0.113.66` and `curl http://203.0.113.66/`. The SSH session works (SPAN cannot
block), SENSOR1 raises 9003002, and `nfdump -R /var/cache/nfdump` shows the flow. Measure latency with
`ping -c 20 203.0.113.66` from PC1: no change compared with no sensor.

**Task 6 — Move the sensor inline (4.4).**

```bash
# FW1
sudo ./span-mirror.sh del eth1
sudo sed -i 's/^alert http/drop http/; s/^alert ssh/drop ssh/' edge.rules
sudo nft -f nftables-inline-ips.conf
sudo suricata -q 0 -S edge.rules --set vars.address-groups.HOME_NET="[10.0.0.0/8]" -D
```

Repeat the PC1 SSH test: the session hangs after the banner — the IPS dropped it. Send the path traversal from OUT1
(`curl "http://10.0.50.10/cgi-bin/show.cgi?file=../../../../etc/passwd"`): no response. Compare `ping` RTTs with
Task 5 (the inline path adds processing delay). Then **stop Suricata** (`sudo pkill suricata`): with `bypass` in the
queue rule, traffic flows again uninspected (**fail-open**). Remove `bypass` (`sed -i 's/ bypass//'`), reload and
stop Suricata again: all permitted traffic now stops (**fail-closed**). Decide which behaviour the business
prefers for an Internet edge and for a payment-card segment.

## 9. Verification

| Check | Expected |
|---|---|
| `fw_simulator.py` | T3 and T4 pass only stateless; T5 and T6 are dropped only by DPI |
| Suricata offline | Two alerts: 9003001 path traversal, 9003002 SSH on port 80 |
| NetFlow | 16 flows; ACK-scan flows show flags `...A....`, 1 packet each |
| Stateful FW1 | `nft list ruleset` shows `ct state`; scapy ACKs do not appear on eth1 |
| SPAN | Suricata on SENSOR1 alerts but cannot block; PC1 SSH session works |
| Inline | SSH and path traversal blocked; RTT higher than in Task 5 |
| Fail-open / fail-closed | With `bypass` traffic continues when Suricata stops; without it traffic stops |

## 10. Expected Output

Produced while writing the lab (Part A):

```text
$ python3 fw_simulator.py edge.pcap
test case                                 stateless       stateful            dpi   (packets passed/dropped)
T1 inbound HTTP to web server              10 / 0         10 / 0         10 / 0
T2 user browses Internet                   10 / 0         10 / 0         10 / 0
T3 ACK scan                                 5 / 0          0 / 5          0 / 5
T4 unsolicited DNS 'reply'                  1 / 0          0 / 1          0 / 1
T5 path traversal on allowed port          10 / 0         10 / 0          3 / 7
T6 SSH on TCP 80                           14 / 0         14 / 0          3 / 11
T7 resolver DNS query                       2 / 0          2 / 0          2 / 0

$ python3 fw_simulator.py edge.pcap -v    (three excerpts)
 21 tcp 203.0.113.66:61000 -> 10.0.10.21:22 A
      stateless=PASS (ACE 2 permit tcp any 10.0.0.0/8 established (ACK/RST bit set))
      stateful=DROP (INVALID (not a SYN and no table entry))
      dpi=DROP (INVALID (not a SYN and no table entry))
 26 udp 203.0.113.66:53 -> 10.0.10.21:51999
      stateless=PASS (ACE 3 permit udp any eq domain 10.0.0.0/8)
      stateful=DROP (NEW connection denied by policy)
 30 tcp 203.0.113.66:50300 -> 10.0.50.10:80 PA
      stateless=PASS (ACE 1 permit tcp any host 10.0.50.10 eq 80)
      stateful=PASS (ESTABLISHED (in connection table))
      dpi=DROP (IPS signature: path traversal in URI)

$ jq ... ids/eve.json   (alerts)
203.0.113.66  50300  10.0.50.10     80  http  LAB DPI path traversal in URI
10.0.10.21    51300  198.51.100.99  80  ssh   LAB APP-CONTROL SSH on a non-SSH port

$ nfdump -R flows -o "fmt:%ts %pr %sap -> %dap %flg %pkt %byt" -O tstart   (abridged)
2027-01-13 08:59:59.117 TCP      198.51.100.40:50110 ->       10.0.50.10:80    ...AP.SF        6      400
2027-01-13 09:00:09.269 TCP       203.0.113.66:61000 ->       10.0.10.21:22    ...A....        1       40
2027-01-13 09:00:09.279 TCP       203.0.113.66:61001 ->       10.0.10.21:80    ...A....        1       40
2027-01-13 09:00:14.311 UDP       203.0.113.66:53    ->       10.0.10.21:51999 ........        1      112
2027-01-13 09:00:19.313 TCP       203.0.113.66:50300 ->       10.0.50.10:80    ...AP.SF        6      398
2027-01-13 09:00:24.385 TCP         10.0.10.21:51300 ->    198.51.100.99:80    ...AP.SF        8      555
Summary: total flows: 16, total bytes: 3572, total packets: 52
```

The T1 and T5 flow records are practically identical (6 packets, 400 vs 398 bytes): flow data cannot see the attack.

Representative output (Part B, FW1):

```text
$ sudo journalctl -k | grep FW1-INVALID | tail -2
kernel: FW1-INVALID IN=eth0 OUT=eth1 SRC=203.0.113.66 DST=10.0.10.21 LEN=40 TTL=63 ID=1 PROTO=TCP SPT=20 DPT=445 WINDOW=8192 RES=0x00 ACK URGP=0
$ sudo tc filter show dev eth1 ingress
filter parent ffff: protocol all pref 49152 matchall chain 0
filter parent ffff: protocol all pref 49152 matchall chain 0 handle 0x1
        action order 1: mirred (Egress Mirror to device eth4) pipe
```

## 11. Troubleshooting Scenarios

**Fault 1 — "The sensor sees traffic but never alerts on web attacks."**

- *Break it:* `sudo ./span-mirror.sh del eth1 && sudo ./span-mirror.sh add eth1 eth4 ingress` (only packets
  *arriving* on eth1, i.e. from PC1, are copied). Offline equivalent: keep only client-side packets —
  `tshark -r edge.pcap -Y "ip.src==203.0.113.66 || ip.src==198.51.100.40 || ip.src==10.0.10.21 || ip.src==10.0.100.53" -w oneway.pcap`
  and run Suricata on `oneway.pcap`.
- *Symptoms:* (measured offline) `eve.json` has 11 `flow` events, 1 `dns`, **no `http` events and no alerts**.
- *Diagnose:* `tshark -r capture -q -z conv,tcp` shows frames in one direction only; Suricata's stream engine never
  sees a completed handshake.
- *Root cause:* SPAN direction `ingress` (on Cisco: `monitor session 1 source interface Gi0/1 rx`).
- *Fix:* mirror **both** directions (`both`, Cisco `both`), or use a TAP; check with conversation statistics.

**Fault 2 — "After maintenance nobody can reach the Internet."**

- *Break it:* load `nftables-inline-ips.conf` with `bypass` removed and do not start Suricata.
- *Symptoms:* all forwarded traffic stops; `nft list ruleset` looks correct; nothing in the drop logs.
- *Diagnose:* `pgrep -a suricata` (no process); `cat /proc/net/netfilter/nfnetlink_queue` (queue 0 missing or
  growing `queue_dropped`).
- *Root cause:* inline IPS in **fail-closed** mode with its engine down.
- *Fix:* start Suricata; decide deliberately between fail-open (`bypass`, hardware bypass NICs) and fail-closed, and
  monitor the IPS process.

**Fault 3 — "The stateless firewall lets an ACK scan map our hosts."**

- *Break it:* load `nftables-stateless.conf`; from OUT1 run `sudo nmap -sA -p 22,80,445 10.0.10.21`.
- *Symptoms:* nmap reports the ports as `unfiltered` (RSTs came back from PC1).
- *Root cause:* ACE 2 tests a header bit, not a session.
- *Fix:* stateful rules (`ct state established,related accept; ct state invalid drop`).

**Fault 4 — "nfdump shows no flows."**

- *Break it:* start softflowd with `-n 10.0.99.10:9995` while nfcapd listens on 2055.
- *Diagnose:* `sudo tcpdump -ni eth0 udp` on SENSOR1 shows datagrams to 9995; `ss -ulnp | grep nfcapd` shows 2055.
- *Fix:* align exporter and collector ports (2055 is the common NetFlow default, 4739 for IPFIX).

## 12. Final Solution

FW1 runs [nftables-stateful.conf](configs/nftables-stateful.conf) as the baseline firewall. DPI is added either
passively (SPAN/TAP to SENSOR1 running [edge.rules](configs/edge.rules) as `alert`) or inline
([nftables-inline-ips.conf](configs/nftables-inline-ips.conf) + `suricata -q 0` with `drop` rules), with the
fail-open/fail-closed choice documented. softflowd exports NetFlow v9 to SENSOR1 for long-term records, and
full PCAP is kept only where a sensor is placed.

Decision summary for the scenario: stateless ACLs cannot replace the edge firewall (T3, T4); a stateful firewall
still passes T5 and T6; only DPI/application control stops them. NetFlow alone is enough for scans and volumes but not
for content; keep a rolling PCAP buffer on the edge sensor.

## 13. Lessons Learned

- "Established" in an ACL is a header-bit test, not state.
- A stateful firewall trusts whatever rides inside an allowed session; DPI and application control read it.
- SPAN/TAP: zero risk to production, no blocking; inline: blocking at the cost of latency and an availability risk —
  choose fail-open or fail-closed on purpose.
- A one-direction copy silently blinds an IDS. Always verify both directions reach the sensor.
- NetFlow answers who/when/how much for months; PCAP answers what, for days. Use both.

## 14. Cleanup and Reset

```bash
# FW1
sudo ./span-mirror.sh del eth1
sudo pkill suricata; sudo pkill softflowd
sudo nft flush ruleset
sudo sysctl -w net.ipv4.ip_forward=0
# SENSOR1
sudo pkill suricata; sudo pkill nfcapd; sudo rm -rf /var/cache/nfdump/*
# analysis VM
rm -rf ids flows oneway.pcap edge.pcap
```

Restore `edge.rules` (`alert` instead of `drop`) and the `bypass` keyword if you edited them, or re-copy the files
from the repository. In GNS3/EVE-NG, stop the nodes and revert them to their clean snapshots or delete the project.
