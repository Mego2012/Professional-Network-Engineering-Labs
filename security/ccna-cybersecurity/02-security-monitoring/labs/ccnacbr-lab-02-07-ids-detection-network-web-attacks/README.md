# Lab 02-07 — IDS Detection Engineering for Network and Web Application Attacks

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-02-07-ids-detection-network-web-attacks` |
| Track / Module | Security — CCNA Cybersecurity — [02 Security Monitoring](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V, GNS3 |
| Requirements | Ubuntu 24.04 + Suricata 7 (free), Kali (free), DVWA (free) — see lab.yaml |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 2.1, 2.3.e, 2.4.f, 2.5, 2.6 |
| Validation status | Static review — the capture generator and **both rule files were run here with Suricata 7.0.3** against the synthetic capture (section 10); live attacks and tcpreplay were not run |

> **Ethics.** All traffic is synthetic or between lab VMs you own. DVWA must stay on an isolated segment.

## 1. Objective

- Explain how signature-based detection turns packets into **alert data**, and what an alert does and does not prove.
- Write Suricata rules for: SYN scan (reconnaissance of the attack surface), SYN flood (DoS), DNS amplification (a DDoS technique), SQL injection, command injection and reflected XSS.
- Use the right inspection buffer (`http.uri` normalised vs `http.uri.raw`, `http.request_body`, `http.user_agent`) and thresholds (`track by_src` vs `by_dst`).
- Read Suricata start-up errors, `fast.log` and EVE JSON (`alert`, `http`, `flow` events) with `jq`.
- Show why encrypted traffic defeats content rules.

**Success criteria (measurable):** with your repaired `broken.rules`, Suricata reports **0 rule-load errors** and exactly **nine** alerts
on `attacks.pcap` (one each for SIDs 9002001–9002007, two for 9002008); you can name the EVE `http` record behind every web alert;
your attack-surface table maps each exposed service to at least one detection or states the gap.

## 2. Scenario

The SOC inherited an IDS sensor and a custom rule file from a contractor. Red-team notes say they ran a scan, three web
attacks, a SYN flood and a DNS amplification test against the lab copy of the web server — but the SOC saw almost nothing.
You must prove which attacks the sensor can detect, fix the rules and document what remains invisible.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| SENSOR | Suricata 7, jq, tcpreplay, Python 3 + scapy | Ubuntu Server 24.04 | Yes | 1 |
| KALI | Optional: replays the capture, or runs the live attacks of lab 02-03 | Kali Linux | Yes | 1 |
| WEB1 | Optional live target (DVWA) | Ubuntu Server 24.04 + Docker | Yes | 1 |
| SW1 | Lab segment with a mirrored/promiscuous port for SENSOR eth1 | GNS3 switch / internal network | Yes | 1 |

The core of the lab (Tasks 1–5) runs entirely on SENSOR in offline (`-r`) mode.

## 4. Topology

```mermaid
flowchart LR
    KALI["KALI 10.20.10.66<br/>tcpreplay / live attacks"] --- SW1(("SW1"))
    WEB1["WEB1 10.20.100.20<br/>DVWA"] --- SW1
    SW1 -. "mirror" .-> S1["SENSOR eth1 (no IP)<br/>Suricata"]
    SENSOR0["SENSOR eth0 10.20.99.50"] --- SW1
```

## 5. IP Addressing Table

| Host | Address | In the capture |
|---|---|---|
| WEB1 | 10.20.100.20 | Web server (80, 443) |
| KALI | 10.20.10.66 | Attacker |
| CL1 | 10.20.10.21 | Normal user |
| Resolver | 10.20.100.53 | Open DNS resolver abused for amplification |
| Victim | 10.20.100.30 | Receives the amplified responses |
| SENSOR | 10.20.99.50 | Management address |

## 6. VLAN Table

Not applicable — detection is done on a mirror port or offline on a pcap.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/gen_attack_pcap.py](scripts/gen_attack_pcap.py) | Builds `attacks.pcap` (610 packets) |
| [rules/broken.rules](rules/broken.rules) | Handed-over rule set with planted faults (start here) |
| [rules/lab.rules](rules/lab.rules) | Working reference rule set (compare only after Task 4) |
| [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md) | Instructor answer key |

## 8. Implementation Steps

**Task 1 — Build the evidence.** On SENSOR: `sudo apt install -y suricata jq tcpreplay python3-scapy`, then
`python3 scripts/gen_attack_pcap.py -o attacks.pcap` and `tcpdump -nn -r attacks.pcap | head -40`. Identify each
attack by eye before any IDS runs.

**Task 2 — Attack surface vs vulnerability (2.1).** From the capture, list WEB1's exposed services (SYN/ACK replies
to the scan: 22, 25, 53, plus 80 and 443). For each, write: exposed? needed? known vulnerability? detection rule?
Example: TCP 80 — needed; vulnerable (SQLi/CMDi/XSS in DVWA); detected by 9002002–9002005. TCP 25 on a web server —
not needed: shrink the surface instead of writing a rule.

**Task 3 — Run the inherited rules.**

```bash
mkdir -p out-broken && suricata -r attacks.pcap -S rules/broken.rules -l out-broken -k none \
  --set vars.address-groups.HOME_NET="[10.20.0.0/16]" 2>&1 | grep -E '^E:|^W:'
cut -c29- out-broken/fast.log | sort | uniq -c
```

`-k none` disables checksum validation (synthetic or offloaded captures often carry checksums the NIC would have filled in).
`-S` loads **only** this rule file. Record which attacks produced no alert.

**Task 4 — Repair (2.5, 2.6).** Fix the faults one at a time and rerun after each. Hints: read the `E:` start-up lines;
compare the payload's case with the content; check which URI buffer is percent-decoded; ask whether a SYN flood is
counted per attacker or per victim; ask which direction DNS *responses* travel. Then compare with `rules/lab.rules`.

**Task 5 — Read alert and protocol data (2.4.f).**

```bash
jq -c 'select(.event_type=="alert") | {sid:.alert.signature_id, src:.src_ip, dst:.dest_ip, dport:.dest_port, flow:.flow_id}' out/eve.json
jq -c 'select(.event_type=="http") | {flow:.flow_id, method:.http.http_method, url:.http.url, ua:.http.http_user_agent, status:.http.status}' out/eve.json
```

Join each web alert to its `http` record by `flow_id`. Note: the alert says the request **looked** malicious; the 200 status
does not prove the injection worked — you need the response body or the server/database logs.

**Task 6 — Encryption and HOME_NET (2.3.e).** (a) Find the session to port 443 in the capture: it carries the same attack but no
rule fires — explain why and list three ways to regain visibility (TLS termination at a reverse proxy/WAF that logs requests,
web-server logs, TLS inspection with an enterprise CA). (b) Rerun with `HOME_NET=[10.30.0.0/16]` and observe zero alerts and
zero errors — the most dangerous kind of failure.

**Task 7 — Optional live replay.** Put SENSOR eth1 in promiscuous mode on the mirrored port, start
`sudo suricata -i eth1 -S rules/lab.rules -k none --set vars.address-groups.HOME_NET="[10.20.0.0/16]"`, and from KALI run
`sudo tcpreplay -i eth0 --mbps 5 attacks.pcap`, or repeat the live attacks from lab 02-03 against DVWA.

## 9. Verification

| Check | Pass condition |
|---|---|
| Rule loading | `grep -c '^E:'` on the start-up output = 0 |
| Detection coverage | `fast.log` = 9 lines, SIDs 9002001–9002008 all present |
| Data reading | Each web alert matched to an EVE `http` record by `flow_id` |
| Surface table | Every exposed port has a "needed?" decision and a detection or a stated gap |
| Encryption | HTTPS session identified, no alert, three compensating controls listed |

## 10. Expected Output

`attacks.pcap` with `rules/lab.rules` (Suricata 7.0.3, run here; the timestamp column is cut — in this offline run it
showed the time of the run, not the packet time):

```text
$ cut -c29- out/fast.log | sort
[**] [1:9002001:1] LAB RECON TCP SYN scan - one source, many ports [**] [Classification: Attempted Information Leak] [Priority: 2] {TCP} 10.20.10.66:61000 -> 10.20.100.20:33
[**] [1:9002002:1] LAB WEB SQL injection tautology in URI [**] [Classification: Web Application Attack] [Priority: 1] {TCP} 10.20.10.66:50101 -> 10.20.100.20:80
[**] [1:9002003:1] LAB WEB SQL injection UNION SELECT in URI [**] [Classification: Web Application Attack] [Priority: 1] {TCP} 10.20.10.66:50102 -> 10.20.100.20:80
[**] [1:9002004:1] LAB WEB command injection in POST body [**] [Classification: Web Application Attack] [Priority: 1] {TCP} 10.20.10.66:50103 -> 10.20.100.20:80
[**] [1:9002005:1] LAB WEB reflected XSS script tag in URI [**] [Classification: Web Application Attack] [Priority: 1] {TCP} 10.20.10.66:50104 -> 10.20.100.20:80
[**] [1:9002006:1] LAB DOS SYN flood to web server [**] [Classification: Attempted Denial of Service] [Priority: 2] {TCP} 10.20.10.66:11729 -> 10.20.100.20:80
[**] [1:9002007:1] LAB DOS DNS amplification - many large DNS responses to one host [**] ... {UDP} 10.20.100.53:53 -> 10.20.100.30:21107
[**] [1:9002008:1] LAB WEB sqlmap user agent [**] [Classification: Web Application Attack] [Priority: 1] {TCP} 10.20.10.66:50101 -> 10.20.100.20:80
[**] [1:9002008:1] LAB WEB sqlmap user agent [**] [Classification: Web Application Attack] [Priority: 1] {TCP} 10.20.10.66:50102 -> 10.20.100.20:80
```

With `rules/broken.rules` (run here):

```text
E: detect-parse: bad option value formatting (possible missing semicolon) for keyword pcre: '"/(%3B|'
E: detect: error parsing signature "alert http any any -> $HOME_NET any (msg:"LAB WEB command injection in POST body"; ...
      1 [**] [1:9002001:1] LAB RECON TCP SYN scan - one source, many ports
      1 [**] [1:9002002:1] LAB WEB SQL injection tautology in URI
      2 [**] [1:9002008:1] LAB WEB sqlmap user agent
```

With `HOME_NET=[10.30.0.0/16]`: `fast.log` is empty (0 lines) and there are no errors.

## 11. Troubleshooting Scenarios

| # | Injected fault | Symptom | Diagnose | Fix |
|---|---|---|---|---|
| 1 | Unescaped `;` in a `pcre` | One rule silently absent | `E:` lines at start-up; `suricata -T -S file` | `\x3b` or `\;` |
| 2 | Missing `nocase` | UNION SELECT not detected | Compare payload case in `tcpdump -A` | Add `nocase` |
| 3 | `http.uri.raw` for decoded text | XSS not detected | EVE `http.url` shows `%3Cscript` | Use `http.uri` |
| 4 | Threshold tracks source, count too high | Flood not detected | Count SYNs per second with `tcpdump | wc -l` | `track by_dst`, realistic count |
| 5 | Rule direction reversed | Amplification not detected | Which side has source port 53? | `udp any 53 -> $HOME_NET any` |
| 6 | Wrong HOME_NET | Nothing at all | `suricata --dump-config | grep -i home_net` | Correct the variable |

## 12. Final Solution

The repaired rule set equals [rules/lab.rules](rules/lab.rules); the reasoning is in [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md).
Your attack-surface table should recommend closing 25/53 on WEB1 (not needed), keeping 22 only from the management VLAN, and
treating the HTTPS gap with TLS termination and web-server logging.

## 13. Lessons Learned

- A rule that does not load produces no alert and, unless you read start-up output, no warning.
- Choose the buffer deliberately: normalised buffers defeat simple encoding tricks; raw buffers see the evasion attempt itself.
- Count floods per **victim**; count scans per **source**.
- Alert data is a pointer to evidence, not the evidence: confirm with protocol records, server logs and responses.
- Encrypted traffic needs a different vantage point, not a better signature.

## 14. Cleanup and Reset

1. `rm -rf out out-broken attacks.pcap` on SENSOR; stop any live Suricata (`sudo pkill suricata`) and turn promiscuous mode off (`sudo ip link set eth1 promisc off`).
2. Restore `rules/broken.rules` from Git if you edited it in place (`git checkout -- rules/broken.rules`) so the next learner gets the faults.
3. Stop DVWA on WEB1 (`docker rm -f $(docker ps -q)`) or revert the VMs.
