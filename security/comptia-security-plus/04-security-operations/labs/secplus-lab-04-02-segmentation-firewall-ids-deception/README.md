# Lab 04-02 — Segmentation, Stateful Firewall, NIDS and a First Honeypot

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-04-02-segmentation-firewall-ids-deception` |
| Track / Module | Security — CompTIA Security+ — [04 Security Operations](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 180 minutes |
| Platforms | GNS3 (Open vSwitch appliance), VirtualBox, Hyper-V |
| Requirements | Ubuntu Server/Desktop 24.04 VMs (nftables, Suricata 7, nginx, tshark), Open vSwitch, Python 3 with scapy — all free; pfSense CE/OPNsense optional |
| Exam mapping | CompTIA Security+ SY0-801 — 4.1.a, 4.1.e, 4.1.f, 4.1.i, 4.1.j, 4.4.e, 4.4.f |
| Validation status | Static review of the VM procedure. Both nftables rulesets were syntax-checked with `nft -c` (nftables 1.0.9); `make_lab_pcap.py`, Suricata 7.0.3 offline against the generated capture, `honeypot.py` (on loopback) and `alert_router.py` were executed while writing the lab and that output is quoted. Live firewall counters, OVS and auditd output is representative |

> **Legal and ethics note.** The scan, the SSH burst and the SQL injection string in this lab are sent only between
> VMs you own on an isolated lab network. A honeypot may record data typed by real people if it is ever exposed;
> keep it inside the lab.

## 1. Objective

- Replace a flat "any-to-any" router with **zone segmentation** and a **rule-based, stateful, deny-by-default**
  firewall (4.1.a, 4.1.j).
- Add **per-source rate limiting** for the published web server, DMZ-to-inside isolation and logging (4.1.j).
- Mirror the server VLAN to an IDS with **port mirroring** and detect a scan, an SSH burst and a SQL injection
  attempt with **Suricata NIDS** rules (4.1.i, 4.4.f).
- Deploy **deception**: a honeypot, a honeyfile and an automatic blocklist (disruption) (4.1.e).
- Route alerts **automatically** by priority with de-duplication (4.1.f, 4.4.e).

## 2. Scenario

A small company network is one big broadcast domain behind a NAT router. The web server in the "DMZ" can open SMB
sessions to the file server, and nobody would notice a scan. Management approves a first security project: zones,
a real firewall policy, an IDS on the server segment, and "something that tells us when someone is poking around
inside".

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Free option |
|---|---|---|---|---|
| FW01 | Zone firewall, NAT | Ubuntu Server 24.04 (nftables) | 1 / 1 GB | Yes |
| OVS1 | VLAN switch with mirror | Open vSwitch (GNS3 appliance or host OVS) | — | Yes |
| LNX01 | User client, internal test source | Ubuntu Desktop 24.04 | 1 / 2 GB | Yes |
| SRV-APP01 | Internal server with honeyfile | Ubuntu Server 24.04 | 1 / 1 GB | Yes |
| HONEY01 | Honeypot | Ubuntu Server 24.04 + `scripts/honeypot.py` | 1 / 512 MB | Yes |
| WEB01 | DMZ web server | Ubuntu Server 24.04 + nginx | 1 / 1 GB | Yes |
| IDS01 | NIDS | Ubuntu Server 24.04 + Suricata 7 | 2 / 4 GB | Yes |
| EXT01 | Simulated Internet client | Ubuntu Desktop 24.04 | 1 / 2 GB | Yes |

## 4. Topology

```mermaid
flowchart TB
    EXT01["EXT01 198.51.100.66"] --- INET(("INET"))
    INET --- FW["FW01<br/>wan 203.0.113.1 / 198.51.100.1<br/>vlan10 .1 · vlan110 .1 · vlan150 .1 · vlan160 .1"]
    FW ===|"trunk 10,110,150,160"| OVS["OVS1"]
    OVS --- LNX01["LNX01 10.0.10.60 (VLAN 10)"]
    OVS --- APP["SRV-APP01 10.0.110.40 (VLAN 110)<br/>honeyfile"]
    OVS --- HON["HONEY01 10.0.110.66 (VLAN 110)<br/>fake SSH/SMB"]
    OVS --- WEB["WEB01 10.0.150.20 (VLAN 150 DMZ)"]
    OVS --- IDSM["IDS01 ens3 10.0.160.20 (VLAN 160)"]
    OVS -. "mirror VLAN 110 + 150 → port7" .-> IDSS["IDS01 ens4 (no IP, promiscuous)"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway |
|---|---|---|---|
| FW01 | wan | 203.0.113.1/24, 198.51.100.1/24 | — |
| FW01 | vlan10 / vlan110 / vlan150 / vlan160 | 10.0.10.1 / 10.0.110.1 / 10.0.150.1 / 10.0.160.1 (/24) | — |
| LNX01 | ens3 | 10.0.10.60/24 | 10.0.10.1 |
| SRV-APP01 | ens3 | 10.0.110.40/24 | 10.0.110.1 |
| HONEY01 | ens3 | 10.0.110.66/24 | 10.0.110.1 |
| WEB01 | ens3 | 10.0.150.20/24 | 10.0.150.1 |
| IDS01 | ens3 / ens4 | 10.0.160.20/24 / none | 10.0.160.1 |
| EXT01 | ens3 | 198.51.100.66/24 | 198.51.100.1 |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports on OVS1 |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | port2 |
| 110 | SERVERS | 10.0.110.0/24 | 10.0.110.1 | port3, port4 |
| 150 | DMZ | 10.0.150.0/24 | 10.0.150.1 | port5 |
| 160 | SECOPS | 10.0.160.0/24 | 10.0.160.1 | port6 |
| — | Mirror destination | — | — | port7 (IDS01 ens4) |

## 7. Configuration Files

| File | Where | Purpose |
|---|---|---|
| [configs/initial/FW01-nftables.conf](configs/initial/FW01-nftables.conf) | FW01 | Flat starting policy (accept everything, NAT) |
| [configs/final/FW01-nftables.conf](configs/final/FW01-nftables.conf) | FW01 | Zone policy, rate limit, DMZ isolation, honeypot blocklist, logging |
| [configs/final/local.rules](configs/final/local.rules) | IDS01 | Four Suricata rules (scan, SSH burst, SQLi, honeypot) |
| [configs/final/honeyfile.rules](configs/final/honeyfile.rules) | SRV-APP01 | auditd watch on a decoy file |
| [scripts/honeypot.py](scripts/honeypot.py) | HONEY01 | Low-interaction honeypot writing JSON events |
| [scripts/make_lab_pcap.py](scripts/make_lab_pcap.py) | Any | Synthetic capture to test the rules offline |
| [scripts/alert_router.py](scripts/alert_router.py) | IDS01 or SIEM01 | Priority routing and de-duplication of alerts |

## 8. Implementation Steps

**Task 1 — Prove the flat network is dangerous (4.1.a)**

1. Load the initial policy on FW01: `sudo nft -f configs/initial/FW01-nftables.conf`. Name the interfaces with
   netplan (`set-name: wan`, VLAN interfaces `vlan10` … `vlan160` on the trunk) so the rules read clearly.
2. From WEB01 (DMZ): `nc -zv 10.0.110.40 22 445` — succeeds. From LNX01: `nc -zv 10.0.150.20 22` — succeeds.
   Record every flow that "works but should not".

**Task 2 — Zone firewall (4.1.a, 4.1.j)**

1. Read `configs/final/FW01-nftables.conf` top to bottom and write down, for each `accept`, the business reason.
   Note the chain policies (`drop`), the state rules first, the explicit DMZ-to-inside drop, and the final `log`.
2. Check and load: `sudo nft -c -f FW01-nftables.conf && sudo nft -f FW01-nftables.conf`; make it persistent by
   copying to `/etc/nftables.conf` and `sudo systemctl enable nftables`.
3. Repeat Task 1 step 2: both now fail; `sudo journalctl -k | grep FW-DMZ-TO-INSIDE` shows the DMZ attempt.
4. Prove that wanted flows still work: LNX01 → `https://10.0.150.20`, LNX01 → DC01 DNS (if DC01 is present), EXT01 →
   `https://203.0.113.1` (DNAT to WEB01).

**Task 3 — Rate limiting (4.1.j)**

1. From EXT01 generate many new connections: `for i in $(seq 1 200); do curl -sk -o /dev/null https://203.0.113.1/ & done; wait`.
2. `sudo nft list meter inet fw web_rl` shows EXT01's address; `sudo nft list ruleset -a | grep -A1 FW-RATELIMIT`
   shows the counter growing; some `curl` calls time out.
3. Discuss: layer-4 rate limiting counts connections, not HTTP requests over one keep-alive connection — a layer-7
   control (nginx `limit_req`, WAF) is needed for that (lab 04-08).

**Task 4 — Port mirroring to the NIDS (4.4.f, 4.1.i)**

1. On the OVS host create the mirror (adapt the bridge and port names):

   ```bash
   sudo ovs-vsctl -- --id=@dst get port port7 \
     -- --id=@m create mirror name=m-ids select-vlan=110,150 output-port=@dst \
     -- set bridge br0 mirrors=@m
   sudo ovs-vsctl list mirror
   ```

   (VirtualBox fallback: put IDS01 ens4 on the same internal network with *Promiscuous Mode: Allow All*.)
2. IDS01: `sudo ip link set ens4 up promisc on && sudo ethtool -K ens4 gro off lro off`; check copies arrive:
   `sudo tshark -i ens4 -c 10`.
3. Install Suricata, set `HOME_NET: "[10.0.0.0/8]"` and `af-packet: - interface: ens4` in `suricata.yaml`, add
   `configs/final/local.rules` to `rule-files`, then `sudo suricata -T -c /etc/suricata/suricata.yaml` and restart.

**Task 5 — Test the rules offline first, then live (4.1.i)**

1. Offline (any Linux with scapy and Suricata):
   `python3 make_lab_pcap.py lab0402.pcap && suricata -r lab0402.pcap -S local.rules -l ./out -k none && cat out/fast.log`.
2. Live, against your own VMs only: LNX01 `nmap -sS -p1-100 10.0.110.40` (allowed by your test plan: temporarily add
   a rule permitting it, or run from a host inside VLAN 110); EXT01 `for i in $(seq 1 10); do nc -zw1 203.0.113.1 22; done`
   is dropped by FW01 — so run the burst against 10.0.110.40 from LNX01 instead; `curl "http://10.0.150.20/item?id=1%20UNION%20SELECT%201"`
   from LNX01. Watch `sudo tail -f /var/log/suricata/fast.log`.

**Task 6 — Deception (4.1.e)**

1. HONEY01: `python3 honeypot.py --bind 10.0.110.66 --ports 2222:ssh,4450:smb --log /var/log/honeypot.jsonl --syslog 10.0.160.10`,
   plus redirects so it answers on the real ports:
   `sudo nft add table ip nat; sudo nft add chain ip nat pre '{ type nat hook prerouting priority -100; }'; sudo nft add rule ip nat pre tcp dport 22 redirect to :2222; sudo nft add rule ip nat pre tcp dport 445 redirect to :4450`.
   Record HONEY01 in the asset register as a decoy.
2. Honeyfile on SRV-APP01: create `/srv/share/finance/passwords-2027.xlsx` (any small file), install
   `configs/final/honeyfile.rules` in `/etc/audit/rules.d/`, `sudo augenrules --load`; then `cat` the file and run
   `sudo ausearch -k honeyfile_access -i`.
3. From LNX01: `ssh -p 22 admin@10.0.110.66` — the honeypot logs it, FW01 logs `HONEYPOT-HIT` and adds LNX01 to
   `@blocklist` (`sudo nft list set inet fw blocklist`); LNX01 now cannot reach any other server for one hour
   (disruption). Remove it with `sudo nft delete element inet fw blocklist '{ 10.0.10.60 }'`.

**Task 7 — Automated alert routing (4.1.f, 4.4.e)**

1. On IDS01 enable EVE JSON alerts (default in Suricata 7) and copy `honeypot.jsonl` from HONEY01 (or receive it by syslog).
2. `python3 alert_router.py --eve /var/log/suricata/eve.json --honeypot honeypot.jsonl` and, optionally,
   `export ALERT_WEBHOOK=http://10.0.160.10:8088/hook` for a lab chat/webhook receiver.
3. Explain each routing decision and why the de-duplication window matters for alert fatigue.

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | DMZ → inside and USERS → DMZ SSH blocked; required flows work | `nc`, `curl`, `FW-DMZ-TO-INSIDE` log lines |
| 2 | Both rulesets pass `nft -c`; final policy loaded and persistent after reboot | `nft list ruleset`, reboot test |
| 3 | Rate-limit meter contains EXT01 and its counter increases under load | `nft list meter inet fw web_rl` |
| 4 | IDS01 ens4 receives copies of VLAN 110/150 traffic | `tshark -i ens4` |
| 5 | Offline and live tests trigger sids 9004201–9004204 | `fast.log` |
| 6 | Honeypot JSON event, `HONEYPOT-HIT` log, blocklist entry, and `honeyfile_access` audit record | Logs |
| 7 | `alert_router.py` pages for P1 and honeypot events, tickets P2 | Script output |

## 10. Expected Output

Real output while writing the lab:

```text
$ nft -c -f configs/final/FW01-nftables.conf; echo "final exit=$?"
final exit=0

$ python3 scripts/make_lab_pcap.py lab0402.pcap
wrote 182 packets to lab0402.pcap

$ suricata -c s.yaml -r lab0402.pcap -S configs/final/local.rules -l . -k none ; cat fast.log
12/29/2025-09:20:07.499993  [**] [1:9004204:1] LAB04-02 Traffic to honeypot HONEY01 [**] [Classification: Potential Corporate Privacy Violation] [Priority: 1] {TCP} 10.0.10.60:52000 -> 10.0.110.66:445
12/29/2025-09:20:00.949999  [**] [1:9004201:1] LAB04-02 TCP SYN scan - many ports from one source [**] [Classification: Attempted Information Leak] [Priority: 2] {TCP} 10.0.10.60:40010 -> 10.0.110.40:10
12/29/2025-09:20:06.449994  [**] [1:9004202:1] LAB04-02 SSH connection burst (possible brute force) [**] [Classification: Attempted Administrator Privilege Gain] [Priority: 1] {TCP} 198.51.100.66:50008 -> 10.0.110.40:22
12/29/2025-09:20:07.349993  [**] [1:9004203:1] LAB04-02 SQL injection attempt in URI (UNION SELECT) [**] [Classification: Web Application Attack] [Priority: 1] {TCP} 198.51.100.66:51000 -> 10.0.150.20:80

$ python3 scripts/honeypot.py --bind 127.0.0.1 --ports 2222:ssh,4450:smb --log honeypot.jsonl   (two test connections)
{"ts": "2026-12-29T22:43:25+00:00", "event": "honeypot_connection", "service": "ssh", "src_ip": "127.0.0.1", "src_port": 48692, "dst_port": 2222, "bytes": 22, "first_bytes": "SSH-2.0-libssh_0.9.6\r\n", "severity": "high"}
{"ts": "2026-12-29T22:43:25+00:00", "event": "honeypot_connection", "service": "smb", "src_ip": "127.0.0.1", "src_port": 44152, "dst_port": 4450, "bytes": 9, "first_bytes": "\u0000\u0000\u0000/\\xffSMBr", "severity": "high"}

$ python3 scripts/alert_router.py --eve eve.json --honeypot honeypot.jsonl
2025-12-29T09:20:00.949999+00:00 TICKET       P2 LAB04-02 TCP SYN scan - many ports from one source src=10.0.10.60 dst=10.0.110.40:10
2025-12-29T09:20:06.449994+00:00 PAGE         P1 LAB04-02 SSH connection burst (possible brute force) src=198.51.100.66 dst=10.0.110.40:22
2025-12-29T09:20:07.349993+00:00 PAGE         P1 LAB04-02 SQL injection attempt in URI (UNION SELECT) src=198.51.100.66 dst=10.0.150.20:80
2025-12-29T09:20:07.499993+00:00 PAGE         P1 LAB04-02 Traffic to honeypot HONEY01 src=10.0.10.60 dst=10.0.110.66:445
2026-12-29T22:43:25+00:00 PAGE         P1 Honeypot ssh connection src=127.0.0.1 dst=honeypot:2222
2026-12-29T22:43:25+00:00 PAGE         P1 Honeypot smb connection src=127.0.0.1 dst=honeypot:4450
summary: {'page': 5, 'ticket': 1, 'daily-report': 0, 'suppressed': 0}
```

The capture uses fixed synthetic timestamps (2025-12-29); `s.yaml` was a minimal Suricata configuration with
`HOME_NET: "[10.0.0.0/8]"`. Suricata reports the packet at which the threshold was crossed, so the scan alert names one
port, not all 40.

Representative live output:

```text
$ sudo nft list set inet fw blocklist
table inet fw {
	set blocklist {
		type ipv4_addr
		flags timeout
		elements = { 10.0.10.60 timeout 1h expires 59m41s }
	}
}
$ sudo ausearch -k honeyfile_access -i | grep -m1 SYSCALL
type=SYSCALL ... syscall=openat success=yes ... comm=cat exe=/usr/bin/cat key=honeyfile_access
```

## 11. Troubleshooting Scenarios

| # | Fault to inject | Symptom |
|---|---|---|
| T1 | Move `ct state established,related accept` below the zone rules and remove it from the top | New connections leave but replies are dropped; everything "times out" |
| T2 | Change the forward chain policy to `accept` | DMZ → inside works again; nothing is logged |
| T3 | Mirror only VLAN 10 (`select-vlan=10`) | No alerts for server attacks; `tshark -i ens4` shows only user traffic |
| T4 | `HOME_NET: "[192.168.0.0/16]"` in `suricata.yaml` | Rules with `-> $HOME_NET` never fire |
| T5 | Honeypot not registered in the asset register, blocklist on | Help desk spends an hour on "LNX01 can't reach anything" |

<details><summary>Answer key</summary>

| # | Diagnosis | Root cause | Fix / lesson |
|---|---|---|---|
| T1 | `nft list ruleset -a`, counters on drop rule rise with reply packets | Return traffic of allowed sessions has no rule | State rules first: a stateful firewall needs `established,related accept` early |
| T2 | `nft list chain inet fw forward` shows `policy accept` | Default allow | Deny by default; explicit allow rules with reasons |
| T3 | `ovs-vsctl list mirror` | Mirror source wrong | Mirror the VLANs that hold the assets you protect; verify with tshark |
| T4 | `suricata --dump-config | grep HOME_NET` | Rule direction uses variable that excludes lab addresses | Set `HOME_NET` correctly; test offline with the lab pcap |
| T5 | `nft list set inet fw blocklist` | Disruption without documentation | Document deception assets and give the SOC a runbook to release blocked hosts |

</details>

## 12. Final Solution

FW01 enforces deny-by-default between USERS, SERVERS, DMZ, SECOPS and the Internet with state tracking, named
allow rules, DMZ isolation, a per-source rate limit on the published web server and logging of drops. OVS1 mirrors
VLANs 110 and 150 to IDS01, where four local Suricata rules detect scanning, SSH bursts, SQL injection in URIs and
honeypot traffic. HONEY01 and the honeyfile give near-zero-false-positive alerts; touching the honeypot puts the source
on a timed blocklist. `alert_router.py` pages P1 and deception events, tickets P2 and suppresses duplicates. Files:
[configs/final](configs/final), [scripts](scripts).

## 13. Lessons Learned

- Segmentation is only as good as the rule base between segments; "allow any" between VLANs is no segmentation.
- Order matters in rule-based firewalls: state first, specific before general, log at the end.
- Layer-4 rate limiting slows floods and brute force but cannot see HTTP requests inside one connection.
- An IDS sees only what the mirror sends it; verify visibility before trusting silence.
- Deception assets give high-confidence alerts but must be isolated, monitored and documented.

## 14. Cleanup and Reset

1. FW01: `sudo nft -f configs/initial/FW01-nftables.conf` (or `sudo nft flush ruleset`) and restore `/etc/nftables.conf`.
2. OVS host: `sudo ovs-vsctl clear bridge br0 mirrors`.
3. IDS01: remove `local.rules` from `suricata.yaml`, `sudo systemctl stop suricata`, delete `/var/log/suricata/*`.
4. HONEY01: stop `honeypot.py`, `sudo nft delete table ip nat`, delete `/var/log/honeypot.jsonl`.
5. SRV-APP01: remove `/etc/audit/rules.d/50-honeyfile.rules`, `sudo augenrules --load`, delete the decoy file.
6. Or revert all VMs to their clean checkpoints and delete the GNS3 project.
