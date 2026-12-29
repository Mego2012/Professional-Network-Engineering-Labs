# Lab 02-10 — Inline IPS, Honeypot and Detection Tuning

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-02-10-ids-ips-honeypot-detection` |
| Track / Module | Security — CCST Cybersecurity — [02 Basic Network Security Concepts](../../README.md) |
| Level | 3 Advanced — run an inline IPS, add deception, tune false positives and troubleshoot a broken sensor |
| Difficulty | Advanced |
| Estimated time | 300 minutes |
| Platforms | GNS3, EVE-NG, CML (6 nodes incl. an unmanaged DMZ switch), VirtualBox (internal networks) |
| Requirements | Ubuntu Server 24.04 (`suricata` 7, `nftables`), Ubuntu/Alpine web server (`nginx`), Ubuntu VM with OpenCanary (`pip install opencanary` in a venv), Kali Linux (`hping3`, `nmap`, `curl`, `dnsutils`) — all free |
| Exam mapping | CCST Cybersecurity 100-160 — 2.1, 2.3 |
| Validation status | Static review, partly executed. **Executed here:** `scripts/eve_summary.py --demo` (output in section 10), `python3 -m json.tool` on the OpenCanary config, `shellcheck`/`ruff` on the scripts, and `nft -c` on the firewall file — nftables parsed every rule and generated the `queue num 0 bypass` bytecode, but the build container's kernel has no NFQUEUE module, so the final check failed there with *No such file or directory*; with the queue lines replaced by `accept` the file passed. Suricata, OpenCanary and the attacks were not run; Suricata output representative |

> **Legal and ethics:** the SYN flood, web attack strings, port scan and DNS-tunnelling-shaped queries are generated
> only between your own VMs on isolated lab networks. `attack-traffic.sh` refuses to run unless the host is on a lab
> subnet and you set `LAB_ATTACK_CONFIRM=yes`. A honeypot must never be usable to attack third parties — it may not
> initiate connections (enforced by the firewall).

## 1. Objective

- Explain the protocol weaknesses abused by each attack (2.1): TCP handshake state (SYN flood), DNS as a covert
  channel, HTTP input handling (SQL injection, path traversal).
- Place an **IPS inline** (Suricata in NFQUEUE mode behind nftables) and compare **IDS** (detect) with **IPS**
  (detect and block) and **fail-open** with **fail-closed** (2.3).
- Deploy a **honeypot** (OpenCanary) in the DMZ and use "any contact = suspicious" as a high-fidelity alert.
- Read **eve.json** and triage with a summary script; tune a **false positive** with a suppression rather than
  deleting the rule.
- Troubleshoot five faults in a broken sensor set-up.

## 2. Scenario

The DMZ web server of *Corp Example* was defaced last year and nobody noticed for days. Management approved an
open-source IPS and a decoy server. You install Suricata inline on the Linux firewall, write a small local rule set
for the attacks seen in the incident, add a honeypot that looks like an old NAS and database, and hand the SOC a
script that turns eve.json into a one-screen triage summary. During the pilot the update team complains about
alerts on every software download — you tune them without losing the detection.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| FW1 | Router + nftables + Suricata inline IPS | Ubuntu Server 24.04, 4 vCPU / 4 GB | 1 |
| WEB1 | DMZ web server | Ubuntu/Alpine + nginx | 1 |
| HONEY1 | OpenCanary honeypot (FTP, SSH, Telnet, HTTP NAS login, MySQL) | Ubuntu Server 24.04 | 1 |
| PC1 | Inside user (later the "compromised" host) | Ubuntu 24.04 (`dnsutils`, `curl`, `nmap`) | 1 |
| ATK1 | Outside attacker; also hosts the "outside DNS" 203.0.113.53 and "update server" 198.51.100.80 | Kali Linux | 1 |
| SW-DMZ | Unmanaged switch for the DMZ | Emulator Ethernet switch | 1 |

## 4. Topology

```mermaid
flowchart LR
    ATK1["ATK1 Kali<br/>203.0.113.66<br/>+ 203.0.113.53 (DNS)<br/>+ 198.51.100.80 (updates)"] -- "eth0 203.0.113.1/24" --- FW1["FW1<br/>nftables + Suricata -q 0"]
    FW1 -- "eth1 172.16.50.1/24" --- SWD["SW-DMZ"]
    SWD --- WEB1["WEB1 nginx<br/>172.16.50.10"]
    SWD --- HONEY1["HONEY1 OpenCanary<br/>172.16.50.20"]
    FW1 -- "eth2 10.0.10.1/24" --- PC1["PC1<br/>10.0.10.21"]
```

```mermaid
flowchart LR
    P["Packet arrives"] --> N{"nftables policy<br/>allowed?"}
    N -- no --> D1["drop + log"]
    N -- yes --> Q["queue num 0 bypass"]
    Q --> S{"Suricata running?"}
    S -- "no (bypass)" --> A["accept without inspection<br/>(fail-open)"]
    S -- yes --> R{"drop rule matched?"}
    R -- yes --> D2["drop + eve.json alert action=blocked"]
    R -- no --> A2["accept (alerts logged as allowed)"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| FW1 | eth0 | 203.0.113.1/24 | Outside |
| FW1 | eth1 | 172.16.50.1/24 | DMZ |
| FW1 | eth2 | 10.0.10.1/24 | LAN (masqueraded to outside) |
| WEB1 | eth0 | 172.16.50.10/24 | Web server, gateway .1 |
| HONEY1 | eth0 | 172.16.50.20/24 | Honeypot, gateway .1 |
| PC1 | eth0 | 10.0.10.21/24 | Inside user, DNS 203.0.113.53 |
| ATK1 | eth0 | 203.0.113.66/24, 203.0.113.53/32, 198.51.100.80/32 | Attacker, outside DNS, update server |

Routing: ATK1 `ip route add 172.16.50.0/24 via 203.0.113.1`; FW1 default route via 203.0.113.66.

## 6. VLAN Table

No 802.1Q VLANs: each zone is a separate FW1 interface (outside, DMZ, LAN).

| Zone | Interface | Subnet | May initiate to |
|---|---|---|---|
| OUTSIDE | eth0 | 203.0.113.0/24 | WEB1 80/443, HONEY1 decoy ports |
| DMZ | eth1 | 172.16.50.0/24 | WEB1 → outside 443 only; HONEY1 → nothing |
| LAN | eth2 | 10.0.10.0/24 | Outside, WEB1 80/443, HONEY1 decoy ports |

## 7. Configuration Files

| File | Where | Purpose |
|---|---|---|
| [configs/nftables-fw1-ips.conf](configs/nftables-fw1-ips.conf) | FW1 | Zone policy, honeypot outbound block, NFQUEUE hand-off with bypass |
| [configs/suricata-ips-snippet.yaml](configs/suricata-ips-snippet.yaml) | FW1 | Address groups, NFQ fail-open, eve.json types, threshold file |
| [configs/local-ips.rules](configs/local-ips.rules) | FW1 | SIDs 9100001–9100007: SYN flood, DNS tunnelling, SQLi, traversal, scanner UA, .exe download, honeypot |
| [configs/threshold.config](configs/threshold.config) | FW1 | Suppression for the update server |
| [configs/opencanary.conf](configs/opencanary.conf) | HONEY1 | `/etc/opencanaryd/opencanary.conf` |
| [scripts/attack-traffic.sh](scripts/attack-traffic.sh) | ATK1 / PC1 | `synflood`, `webattacks`, `honeyprobe`, `dnstunnel`, `fpdownload` |
| [scripts/eve_summary.py](scripts/eve_summary.py) | FW1 / analyst | Triage summary of eve.json (`--demo` for synthetic data) |

## 8. Implementation Steps

### Task 1 — Firewall and services

FW1: addresses, `net.ipv4.ip_forward=1`, nftables file with the `queue` lines temporarily replaced by `accept`
(`sed 's/queue num 0 bypass/accept/'`). WEB1: `sudo apt install -y nginx`. ATK1: add the two extra addresses, start
`sudo python3 -m http.server 80 --bind 198.51.100.80` in a directory containing `updates/agent-setup.exe` (any small
file) and `sudo tcpdump -ni eth0 udp port 53` as the "outside DNS" (queries are enough; no answers needed). Verify the
policy matrix in section 6 with `curl`/`nc`.

### Task 2 — Baseline: attacks without an IPS

Run every mode of `attack-traffic.sh` and note the results: SYN flood fills WEB1's backlog (`ss -s` on WEB1 shows
many `SYN-RECV`; with SYN cookies on it stays reachable — see Lab 02-01), the attack URLs reach nginx (`access.log`),
the DNS queries leave the network. Nobody is alerted.

### Task 3 — Suricata in IPS mode

```bash
sudo apt install -y suricata && sudo suricata-update            # ET Open rules into suricata.rules
sudo cp local-ips.rules /etc/suricata/rules/local.rules && sudo cp threshold.config /etc/suricata/
# merge suricata-ips-snippet.yaml into /etc/suricata/suricata.yaml (vars, nfq, rule-files, eve types)
sudo suricata -T -c /etc/suricata/suricata.yaml -v              # test the configuration and rules
sudo systemctl stop suricata                                     # the packaged unit uses af-packet IDS mode
sudo suricata -c /etc/suricata/suricata.yaml -q 0 -D             # IPS on NFQUEUE 0
sudo nft -f /etc/nftables.conf                                   # now with the queue lines
```

Re-run each attack. Expected: SQLi and traversal get no response (connection reset/timeout) and appear as
`"action":"blocked"`; the SYN flood is dropped above the rate; the scanner UA is alerted but allowed; DNS tunnelling
is alerted after 20 long queries in 60 s.

### Task 4 — Honeypot

On HONEY1: `python3 -m venv /opt/oc && /opt/oc/bin/pip install opencanary`, copy the config to
`/etc/opencanaryd/opencanary.conf`, start with `/opt/oc/bin/opencanaryd --start`. From ATK1 run `honeyprobe`; from
PC1 `nmap -p 22,3306 172.16.50.20`. OpenCanary logs JSON lines (`/var/tmp/opencanary.log`) with source IP, port and
the login attempt; Suricata SID 9100007 fires once per source. Explain why a contact from **inside** is more serious
than one from outside.

### Task 5 — Triage with the summary script

`sudo python3 eve_summary.py /var/log/suricata/eve.json`. Compare with `--demo`. Write a three-line ticket per
finding (what, source, recommended action).

### Task 6 — False-positive tuning

Remove the suppression line, reload rules (`sudo suricatasc -c reload-rules`, or restart), and run `fpdownload` from
PC1: SID 9100006 fires for the legitimate update server. Restore the suppression: the update server no longer alerts,
while a download of `http://203.0.113.66/tool.exe` still does. Record why suppressing by destination is better than
disabling the rule.

### Task 7 — Faults

Work through section 11.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| IPS mode | `sudo suricatasc -c running-mode` or the start log | `NFQ` / `nfq` runmode with queue 0 |
| Traffic inspected | `sudo nft list chain inet fw forward` | Counters on queue rules increase |
| Blocks | `jq -c 'select(.event_type=="alert") \| [.alert.signature_id,.alert.action]' eve.json` | 9100001/3/4 `blocked` |
| Detections | same | 9100002, 9100005, 9100007 `allowed` |
| Honeypot | `tail /var/tmp/opencanary.log` | JSON with `src_host`, `dst_port`, credentials tried |
| Tuning | eve.json after `fpdownload` | No 9100006 for 198.51.100.80 |
| Honeypot containment | From HONEY1: `curl -m 3 http://198.51.100.80` | Fails; `HONEYPOT-OUTBOUND` in `journalctl -k` |

### Success criteria (measurable)

- [ ] 3 attack types blocked inline (SYN flood above the rate, SQLi, traversal) with `action: blocked` evidence.
- [ ] 3 detections without blocking (scanner UA, DNS tunnelling, honeypot) with eve.json evidence.
- [ ] Inside contact to the honeypot identified as the highest-priority finding.
- [ ] False positive for the update server suppressed; detection for other hosts unchanged.
- [ ] 5/5 faults diagnosed with the observation that proves the cause.

## 10. Expected Output

Executed here — `python3 scripts/eve_summary.py --demo` (synthetic events):

```text
events read: 43

ALERTS BY SIGNATURE
  count  action   signature
      3  blocked  LAB DoS SYN flood toward HOME_NET
      2  allowed  LAB connection attempt to honeypot - investigate source
      1  blocked  LAB web attack SQL injection UNION SELECT in URI
      1  blocked  LAB web attack path traversal in raw URI
      1  allowed  LAB scanner user agent sqlmap
      1  allowed  LAB executable download over HTTP
      1  allowed  LAB possible DNS tunnelling - long query names

TOP ALERT SOURCES
  203.0.113.66     7
  10.0.10.21       3

DNS QUERY NAMES LONGER THAN 60 CHARACTERS
  10.0.10.21       30 of 30 queries (100 %), e.g. ujzde8gxd6ncf10epf91dhodzdoc9is0j8ht9lgm...

HONEYPOT CONTACTS (no legitimate reason to connect)
  203.0.113.66     1  outside scanner
  10.0.10.21       1  INSIDE host - possible compromise / lateral movement

TRIAGE
  - some alerts were only logged (allowed): confirm whether these rules should block
  - 10.0.10.21: isolate and inspect for a DNS tunnelling tool
  - 10.0.10.21: touched the honeypot from inside - investigate the host
```

Representative Suricata eve.json alert:

```json
{"timestamp":"2026-01-15T09:00:40.112+0000","event_type":"alert","src_ip":"203.0.113.66","src_port":51522,
 "dest_ip":"172.16.50.10","dest_port":80,"proto":"TCP","alert":{"action":"blocked","signature_id":9100003,
 "signature":"LAB web attack SQL injection UNION SELECT in URI","category":"Web Application Attack"}}
```

## 11. Troubleshooting Scenarios

Inject one at a time.

| # | Injected fault | Symptom |
|---|---|---|
| F1 | Start Suricata with the packaged service (`-i eth1`, af-packet) instead of `-q 0` | Attacks succeed; eve.json shows the same alerts but `action: allowed` |
| F2 | `HOME_NET: "[10.0.10.0/24]"` | The SYN flood against WEB1 is no longer dropped or alerted; other detections look normal |
| F3 | Remove `bypass` from the queue rules, then stop Suricata | All forwarded traffic stops; the firewall itself still answers ping |
| F4 | Delete the suppression and change rule 6 to `drop` | Software updates fail for every PC |
| F5 | Delete the `HONEYPOT-OUTBOUND` rule and add `iifname $DMZ oifname $OUTSIDE accept` "for updates" | HONEY1 can reach the Internet; no alert anywhere |

<details><summary>Answer key</summary>

**F1** — IDS vs IPS: in af-packet IDS mode Suricata only sees a copy of the traffic; `drop` rules raise alerts but
nothing is blocked. Startup log shows the runmode (`autofp`/af-packet) and no NFQ; `nft` queue counters rise while
Suricata reads nothing from the queue (with `bypass` traffic still flows). Fix: run with `-q 0` (or set the unit's
options accordingly).

**F2** — Rule 1 matches only destinations in `$HOME_NET`; WEB1 (172.16.50.10) is now outside it, so the SYN flood
against the DMZ is not dropped. The honeypot rule uses its own `$HONEYPOT` variable and keeps working; DNS tunnelling
from PC1 keeps working. Lesson: address variables are part of the rules — an incomplete HOME_NET silently disables
detection. Fix: include every protected network.

**F3** — Without `bypass`, a queue with no listener drops packets: the IPS fails **closed**. `nft list ruleset`
counters rise on queue rules, Suricata is not running (`pgrep suricata` empty). Decide per business need: fail-closed
for high-security zones, fail-open (bypass, `nfq.fail-open`) where availability matters more — and alert on sensor
failure either way.

**F4** — A broad rule converted to `drop` blocks legitimate business traffic (false positive with impact). eve.json:
9100006 `blocked` for 198.51.100.80. Fix: restore the suppression and keep broad rules in alert mode until tuned.
Lesson: tune before you block.

**F5** — A compromised honeypot with outbound access becomes an attack platform. Nothing alerts because the
containment rule (which also logged) is gone and the new accept matches first. Fix: restore the drop + log rule
before any DMZ accept, and review rule order. Lesson: deception systems need stricter containment than production
servers.

</details>

## 12. Final Solution

FW1 enforces the zone policy and hands all allowed traffic to Suricata on NFQUEUE 0 (fail-open by design, with
sensor monitoring). Local rules block SYN floods above a rate, SQL injection and path traversal to WEB1, and alert on
scanner user agents, DNS-tunnelling-shaped queries, executable downloads (suppressed for the update server) and any
honeypot contact. HONEY1 runs OpenCanary with five decoy services and cannot initiate connections. Analysts triage
eve.json with `eve_summary.py`.

## 13. Lessons Learned

- IDS sees, IPS decides: only an inline sensor can block, and it adds a failure point (fail-open vs fail-closed).
- Rule variables (HOME_NET) and the deployment mode matter as much as the rule text.
- Honeypots give few, high-quality alerts — especially when an inside host touches them.
- Tune false positives narrowly (suppress by host) instead of disabling detection.

## 14. Cleanup and Reset

1. FW1: `sudo pkill -f "suricata -c"` (the instance you started), `sudo nft flush ruleset`, remove the local rules and
   threshold file, `sudo systemctl disable --now suricata` if it was enabled.
2. HONEY1: `/opt/oc/bin/opencanaryd --stop`, `sudo rm -rf /opt/oc /etc/opencanaryd /var/tmp/opencanary.log`.
3. ATK1: stop the HTTP server and tcpdump, remove the extra addresses.
4. Or revert all VMs to their snapshots / delete the emulator project.
