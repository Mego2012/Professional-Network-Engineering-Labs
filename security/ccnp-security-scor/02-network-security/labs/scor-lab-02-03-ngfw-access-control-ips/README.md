# Lab 02-03 — NGFW Fundamentals: Deployment Models, Access Control and Intrusion Prevention

| Item | Value |
|---|---|
| Lab ID | `scor-lab-02-03-ngfw-access-control-ips` |
| Track / Module | Security — CCNP Security SCOR — [02 Network Security](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 240 minutes |
| Platforms | One Linux VM (namespaces), or GNS3 / CML (4 nodes) / EVE-NG; VirtualBox or VMware Workstation for the single-VM path |
| Requirements | Ubuntu 24.04 with nftables, Suricata 7, python3-scapy, curl. Optional Cisco path: FTDv + FMCv 7.4+ on the evaluation licence |
| Exam mapping | Cisco 350-701 SCOR v2.0 — 2.1, 2.8 |
| Validation status | Open-source path **executed** while writing the lab (nftables in four network namespaces, Suricata 7.0.3 on a scapy-built pcap) — section 10 quotes the real output. FTD/FMC steps are static review |

## 1. Objective

- Compare firewall and IPS deployment models — routed, transparent, inline set, inline tap, passive (IDS) — and
  high-availability options (failover pair, clustering), and place NGFW, IPS and other controls in a design.
- Build the parts of an FTD access control policy (ACP) and know which engine does what: prefilter, Security
  Intelligence (SI), ACP rules with zones, networks, ports, applications (AVC) and URLs, file/malware policy,
  intrusion policy (Snort 3), default action and logging.
- Reproduce the same logic with nftables (stateful zone policy, SI block set) and Suricata (intrusion rules), and
  prove it with measurable tests.

## 2. Scenario

*corp.example.com* publishes a web portal in a DMZ and lets users browse the Internet. The design board wants a
next-generation firewall that: drops anything to or from threat-intelligence-listed addresses before deeper
inspection; publishes only HTTPS from the Internet; prevents the DMZ from initiating connections inward; blocks
risky applications and URL categories; detects SQL injection, traversal, beaconing and test malware.

## 3. Required Devices

| Device | Image | Role |
|---|---|---|
| FW1 | Ubuntu 24.04 with nftables + Suricata (or FTDv 7.4 managed by FMCv) | Routed NGFW with outside, inside, dmz zones |
| INSIDE-PC | Ubuntu 24.04 | Client |
| DMZ-WEB | Ubuntu 24.04 with nginx | Published portal |
| OUTSIDE | Ubuntu 24.04 with scapy | Internet host; secondary IP 198.51.100.66 plays a TI-listed host |

Single-VM alternative: `scripts/build-netns.sh` creates the four nodes as network namespaces (`lab-fw`, `lab-in`,
`lab-dmz`, `lab-out`) on one VM.

## 4. Topology

```mermaid
flowchart LR
    O["OUTSIDE<br/>203.0.113.10<br/>198.51.100.66 (TI-listed)"] ---|"outside zone"| FW["FW1<br/>NGFW (routed)"]
    FW ---|"inside zone 10.0.10.0/24"| I["INSIDE-PC 10.0.10.10"]
    FW ---|"dmz zone 172.16.100.0/24"| D["DMZ-WEB 172.16.100.10"]
```

Packet path through FTD (simplified): ingress → **prefilter** (fastpath/block/analyse tunnels, by L2–L4) →
**Security Intelligence** (IP, URL, DNS block lists) → **ACP** rules in order (zones, networks, ports, applications,
URLs, users, SGTs) → for allowed traffic the rule's **file policy** and **intrusion policy** inspect the session →
default action → egress. Snort needs a few packets to identify the application, so early packets of a flow may pass
before an AVC rule can match.

## 5. IP Addressing Table

| Node | Interface | IPv4 | Gateway |
|---|---|---|---|
| FW1 | eth0 / veth-out (outside) | 203.0.113.1/24 | — |
| FW1 | eth1 / veth-in (inside) | 10.0.10.1/24 | — |
| FW1 | eth2 / veth-dmz (dmz) | 172.16.100.1/24 | — |
| INSIDE-PC | eth0 | 10.0.10.10/24 | 10.0.10.1 |
| DMZ-WEB | eth0 | 172.16.100.10/24 | 172.16.100.1 |
| OUTSIDE | eth0 | 203.0.113.10/24, 198.51.100.66/32 | 203.0.113.1 |

## 6. VLAN Table

Not applicable — each zone is a separate routed link. (On FTD the same zones could be subinterfaces on one trunk.)

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/nftables/fw-zones.nft](configs/nftables/fw-zones.nft) | Zone policy: SI set (prefilter priority -10), rules R1–R4, default drop with log |
| [configs/suricata/local.rules](configs/suricata/local.rules), [configs/suricata/suricata-lab.yaml](configs/suricata/suricata-lab.yaml) | Five lab IPS rules (sids 9900001–9900005) and minimal offline config |
| [scripts/build-netns.sh](scripts/build-netns.sh) | Builds the namespace topology and loads the policy (`down` removes it) |
| [scripts/test-policy.sh](scripts/test-policy.sh), [scripts/listen.py](scripts/listen.py) | 8 flow tests with expected verdicts and rule counters |
| [scripts/make_pcap.py](scripts/make_pcap.py) | Writes a 37-packet pcap: 2 benign flows and 5 attack patterns (incl. the EICAR test string) |

## 8. Implementation Steps

### Part A — Deployment models (pen and paper, 20 min)

Complete the table, then choose a model for (a) the DMZ edge, (b) an internal segment where re-addressing is
impossible, (c) a proof-of-concept that must not affect traffic.

| Model | Traffic path | Can block? | Typical use |
|---|---|---|---|
| Routed (FTD default) | L3 hop between zones | Yes | Internet edge, DMZ, segment routing |
| Transparent | L2 "bump in the wire", bridge groups (BVI for management) | Yes | Insert without re-addressing |
| Inline set (IPS-only interfaces) | Interface pair, no L2/L3 identity | Yes (and optional *tap mode* = copy only) | Pure IPS behind an existing firewall |
| Passive | SPAN/TAP copy | No (detect only) | IDS, visibility, PoC |
| HA failover pair | Active/standby, state link | — | Two-box resilience |
| Clustering | Several units act as one, flow owners/directors | — | Throughput scaling in a data centre |

### Part B — Zone policy on nftables (runnable)

```bash
sudo apt install -y nftables suricata python3-scapy curl
sudo bash scripts/build-netns.sh            # lab namespaces up; policy loaded
sudo bash scripts/test-policy.sh            # 8 flow tests with PASS/FAIL
sudo ip netns exec lab-fw nft list ruleset  # read the counters per rule
```

On the 4-VM topology load the file on FW1 after renaming the interfaces:
`sed 's/veth-out/eth0/;s/veth-in/eth1/;s/veth-dmz/eth2/' configs/nftables/fw-zones.nft | sudo nft -f -`.

Map each nftables element to its FTD counterpart:

| nftables | FTD / FMC |
|---|---|
| `chain prefilter` priority -10 with `@ti_block` | Prefilter policy + Security Intelligence network block list (Cisco Talos feed + custom list) |
| `ct state established,related accept` | Stateful inspection (connection table) — implicit on FTD |
| Rules R1–R4 with `iifname`/`oifname` | ACP rules with source/destination security zones |
| `counter log prefix` | Per-rule logging (beginning/end of connection) to FMC or syslog |
| `policy drop` + final log rule | ACP default action *Block all traffic* with logging |
| (no equivalent) | AVC application conditions, URL category/reputation, users, SGTs, file policy — need deep inspection (Snort) |

### Part C — Intrusion rules on Suricata (runnable)

```bash
mkdir -p /tmp/ips && cp configs/suricata/* /tmp/ips/ && python3 scripts/make_pcap.py /tmp/ips/lab-traffic.pcap
cd /tmp/ips && suricata -c suricata-lab.yaml -S local.rules -r lab-traffic.pcap -l . -k none
cat fast.log
```

Read each rule: which **buffer** it inspects (`http.uri`, `http.uri.raw`, `http.user_agent`, `dns.query`,
`file.data`) and why `flow:established,to_server` reduces false positives. Change sid 9900002 back to `http.uri`
and re-run: it no longer fires, because the normalised URI no longer contains `../` — the IPS must inspect the raw
buffer for traversal patterns.

To run inline (IPS mode) instead of offline, queue the inspected flows from nftables to Suricata:
add `queue num 0 bypass` instead of `accept` on rule R1 and start `suricata -q 0`; `drop` rules (instead of `alert`)
then block. `bypass` lets traffic pass if Suricata is not running (fail-open — compare with FTD's *Snort fail-open*
setting).

### Part D — The same policy on FTD with FMC (Cisco path, static review)

1. *Devices → Device Management → Add Device* (registration key and NAT ID set on FTD with `configure manager add`).
   Assign licences: Essentials, plus IPS, Malware Defense and URL for this lab (evaluation).
2. *Objects → Interface* — security zones `outside`, `inside`, `dmz`; assign to interfaces in *Devices → Interfaces*.
3. *Policies → Access Control → Prefilter* — default *Analyse all tunnel traffic*.
4. *Policies → Access Control → (ACP) → Security Intelligence* — block list *Cisco-Intelligence-Feed* categories
   (e.g. Malware, CnC, Phishing) and a custom *Network List* `TI-BLOCK` containing 198.51.100.66 and 192.0.2.128/25;
   *DNS policy* with the matching domain list.
5. ACP rules, in order:

| # | Name | Zones | Networks / ports | Application / URL | Action | Inspection |
|---|---|---|---|---|---|---|
| 1 | Block-risky-apps | inside → outside | any | Applications with risk *Very High* or *High*; tag *anonymizer/proxy* | Block with reset | — |
| 2 | Block-URL-categories | inside → outside | any | URL categories *Malware Sites*, *Gambling*; reputation *Untrusted* and worse | Block | — |
| 3 | Inside-to-DMZ-web | inside → dmz | DMZ-WEB, HTTP/HTTPS | — | Allow | Intrusion policy + file policy |
| 4 | Inside-to-Internet | inside → outside | any, HTTP/HTTPS/DNS | — | Allow | Intrusion policy + file policy |
| 5 | Publish-HTTPS | outside → dmz | DMZ-WEB, HTTPS | — | Allow | Intrusion policy |
| 6 | DMZ-to-inside-deny | dmz → inside | any | — | Block, log | — |
| — | Default action | | | | Block all traffic, log at beginning | |

6. *Policies → Malware & File* — new file policy: rule *Block Malware* for application protocol HTTP/SMTP, file
   types Executables/PDF/Office, with *Spero* and *Dynamic Analysis* (cloud) as licensed; *Store files: malware*.
7. *Policies → Intrusion* — new policy based on *Balanced Security and Connectivity* (Snort 3), mode *Prevention*;
   raise the SQL injection and web attack rule groups to *Block*; set `HOME_NET` in the *variable set*.
8. Deploy; generate the attacks with `make_pcap.py` traffic replayed from OUTSIDE (`tcpreplay` after rewriting
   addresses) or with `curl` (`/item?id=1 UNION SELECT`) and EICAR downloaded from DMZ-WEB.
9. Read *Analysis → Connections → Events*, *Analysis → Intrusions → Events*, *Analysis → Files → Malware Events*.
   On FTD: `show access-control-config`, `packet-tracer input inside tcp 10.0.10.10 40000 172.16.100.10 80 detailed`,
   `system support trace` and `show snort statistics`.

## 9. Verification

| # | Success criterion (measurable) | How |
|---|---|---|
| 1 | 8/8 PASS in `test-policy.sh` | Script |
| 2 | SI drop counters > 0 for 198.51.100.66 and the flow never reaches rule R2 | `nft list chain inet acp prefilter` |
| 3 | Suricata on the pcap: exactly 5 alerts, sids 9900001–9900005 once each, no alert on the 2 benign flows | `fast.log`, `eve.json` |
| 4 | Deployment-model table complete and a justified choice for (a), (b), (c) | Review |
| 5 | (Cisco path) Connection events show rules 1–6 and the default action hit; intrusion events for SQLi; a malware event for EICAR with disposition *Malware* | FMC |
| 6 | (Cisco path) `packet-tracer` shows the ACP rule id and the final *ALLOW*/*DROP* | FTD CLI |

## 10. Expected Output

Real output from the namespace lab (kernel 6.x, nftables, curl):

```text
$ sudo bash scripts/test-policy.sh
PASS  allow  expected allow inside  -> dmz web :80        (R1)
PASS  block  expected block inside  -> dmz ssh :22        (default)
PASS  allow  expected allow inside  -> internet web :80   (R2)
PASS  block  expected block inside  -> TI-listed host     (SI)
PASS  allow  expected allow outside -> dmz :443           (R3)
PASS  block  expected block outside -> dmz :80            (default)
PASS  block  expected block dmz     -> inside ssh         (R4)
PASS  block  expected block outside -> inside             (default)
--- rule counters
ct state established,related counter packets 27 bytes 1782 accept
iifname "veth-in" oifname "veth-dmz" ip daddr @dmz_web tcp dport { 80, 443 } counter packets 1 bytes 60 accept
...
iifname "veth-dmz" oifname "veth-in" counter packets 2 bytes 120 log prefix "DMZ-TO-INSIDE " drop
counter packets 6 bytes 360 log prefix "ACP-DEFAULT " drop
```

Real output of Suricata 7.0.3 (`fast.log`, timestamps removed):

```text
[**] [1:9900003:1] LAB suspicious user-agent beacon [**] [Classification: A Network Trojan was detected] [Priority: 1] {TCP} 10.0.10.10:40004 -> 203.0.113.10:80
[**] [1:9900001:1] LAB SQL injection attempt in URI [**] [Classification: Web Application Attack] [Priority: 1] {TCP} 203.0.113.10:40002 -> 172.16.100.10:80
[**] [1:9900002:1] LAB path traversal in URI [**] [Classification: Web Application Attack] [Priority: 1] {TCP} 203.0.113.10:40003 -> 172.16.100.10:80
[**] [1:9900004:1] LAB DNS query to TI-listed domain [**] [Classification: Potentially Bad Traffic] [Priority: 2] {UDP} 10.0.10.10:53001 -> 10.0.10.53:53
[**] [1:9900005:1] LAB EICAR test string over HTTP [**] [Classification: Potential Corporate Privacy Violation] [Priority: 1] {TCP} 172.16.100.10:80 -> 10.0.10.10:40005
```

With sid 9900002 using `http.uri` instead of `http.uri.raw`, the same run produced only 4 alerts (the traversal was
missed) — observed while writing this lab.

Representative FTD output:

```text
> packet-tracer input inside tcp 10.0.10.10 40000 172.16.100.10 22 detailed
...
Phase: 4
Type: ACCESS-LIST
Subtype: log
Result: DROP
Config:
access-group CSM_FW_ACL_ global
access-list CSM_FW_ACL_ advanced deny ip any any rule-id 268434432 event-log flow-start
access-list CSM_FW_ACL_ remark rule-id 268434432: ACCESS POLICY: LAB-ACP - Default
...
Action: drop
Drop-reason: (acl-drop) Flow is denied by configured rule
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause and fix |
|---|---|---|---|---|
| 1 | Remove `ct state established,related accept` | Every allowed test now fails (SYN passes, SYN-ACK dropped) | Default-drop counter rises on return traffic | Stateless rule set — restore the state rule (FTD is always stateful) |
| 2 | Move rule R4 (DMZ→inside drop) below a broad `iifname "veth-dmz" accept` | DMZ reaches inside | `nft list chain` counters | First match wins — order specific denies before broad allows (FMC shows *rule shadowing* warnings) |
| 3 | Change sid 9900002 to `http.uri` | Traversal not detected | Section 10 note | Normalisation; use the raw buffer for encoding/traversal checks |
| 4 | (FTD) Put the AVC block rule below an allow-any rule for inside→outside | Risky apps allowed | Connection events show the allow rule | Order; AVC rules must precede broader allows |
| 5 | (FTD) Allow rule without an intrusion policy | No intrusion events for SQLi | Rule *Inspection* tab empty | Intrusion and file policies are attached per allow rule (or as the default-action intrusion policy) |

## 12. Final Solution

The files in `configs/` are the final state; the FTD rule table in Part D is the solution for the Cisco path. Deployment
choices: (a) routed FTD HA pair, (b) transparent mode, (c) passive interface or inline tap.

## 13. Lessons Learned

- An NGFW is a pipeline: cheap decisions first (prefilter, SI), expensive deep inspection (AVC, URL, file, IPS) only
  for traffic that is allowed.
- Rule order and the default action decide the security posture; logging on block rules and the default action is
  what makes the policy auditable.
- IPS quality depends on inspecting the right normalised or raw buffer and on tuning (base policy, variables).
- Inline vs passive and fail-open vs fail-closed are design decisions with availability trade-offs.

## 14. Cleanup and Reset

```bash
sudo bash scripts/build-netns.sh down      # removes the four namespaces and their nftables ruleset
rm -rf /tmp/ips
```

Cisco path: delete the lab ACP, file and intrusion policies in FMC, unregister the FTD (*Devices → Delete*), and
power off the evaluation VMs.
