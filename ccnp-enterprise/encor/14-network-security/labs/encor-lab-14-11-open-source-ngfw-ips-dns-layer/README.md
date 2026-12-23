# Lab 14-11 — NGFW Functions with Open-Source Tools: Inline IPS, Application ID, SNI/URL Filtering and Protective DNS

**Scope:** Exam — ENCOR 350-401 v1.2

| Item | Value |
|---|---|
| Lab ID | `encor-lab-14-11-open-source-ngfw-ips-dns-layer` |
| Track / Module | CCNP ENCOR — [14 Network Security](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | Catalyst 8000V 17.x (CML reference image; IOL-XE on CML-Free), Ubuntu FW1 with nftables + Suricata + unbound, Ubuntu PC1 and INET (all free). 4 nodes — fits CML-Free. No Cisco Secure Firewall licence needed |
| Exam mapping | ENCOR 350-401 v1.2 — 5.4.a Threat defense, 5.4.c Next-generation firewall |
| Validation status | Static review — router config checked by `tools/lint_configs.py`; the nftables file was parsed with `nft -c`; Suricata rules were not loaded; nothing was run on an emulator |

## 1. Objective

- Build the NGFW functions listed in Lab 14-09's requirements table: stateful policy, inline IPS, application identification, URL/category filtering, file reputation and DNS-layer security.
- Queue traffic from nftables to Suricata (NFQUEUE) and understand the verdict path.
- Write and test Suricata rules that act on application protocol, TLS SNI, HTTP URI and file hashes.
- Force DNS through a protective resolver and block DNS bypass.
- Investigate events in `eve.json` with `jq` and relate them to the firewall counters.
- Decide between fail-open and fail-closed inspection and justify the choice.

## 2. Scenario

Following the gap analysis of Lab 14-09, the branch gets a proof of concept for next-generation firewall
functions before buying a commercial platform (for example Cisco Secure Firewall Threat Defense, whose inspection
engine is Snort-based). The policy owner wants five things proved: SSH may not leave the site on any port, gambling
sites are blocked even over HTTPS, a known malicious download path and attack pattern are dropped, a known-bad file is
detected, and infected hosts cannot resolve command-and-control domains.

| NGFW function | Commercial concept | Lab implementation |
|---|---|---|
| Stateful access control | Access control policy | nftables `forward` chain, default drop |
| Application identification | AppID / OpenAppID | Suricata app-layer protocol in rule header (`ssh`, `tls`, `http`, `dns`) |
| URL/category filtering | URL filtering by category | `tls.sni` and `http.uri` rules |
| Intrusion prevention | IPS policy (Snort rules) | Suricata `drop` rules in NFQUEUE mode |
| File / malware policy | File policy, malware cloud lookup | `filesha256` list |
| DNS-layer security | DNS policy / protective DNS | unbound `always_nxdomain` + DNS bypass block |
| Event analysis | Event viewer / SIEM | `eve.json` + `jq` |

## 3. Required Devices

| Device | Role | Suggested image | Qty |
|---|---|---|---|
| FW1 | Linux NGFW (2 NICs) | Ubuntu 22.04/24.04 with `nftables`, `suricata`, `unbound`, `jq` (free) | 1 |
| R1 | Edge router | Catalyst 8000V 17.x (CML reference); CML-Free: IOL-XE | 1 |
| PC1 | Inside user | Ubuntu 22.04/24.04 with `curl`, `openssh-client`, `dnsutils` (free) | 1 |
| INET | Internet web/SSH host | Ubuntu 22.04/24.04 with `nginx`, `openssh-server`, `openssl` (free) | 1 |

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1 10.0.10.10<br/>DNS 10.0.10.1"] -- "10.0.10.0/24" --- FW1["FW1 NGFW<br/>eth0 10.0.10.1 / eth1 10.255.1.2<br/>nftables → NFQUEUE 0 → Suricata<br/>unbound protective DNS"]
    FW1 -- "10.255.1.0/30" --- R1["R1<br/>Gi2 10.255.1.1<br/>Gi1 203.0.113.1"]
    R1 -- "203.0.113.0/30" --- INET["INET 203.0.113.2<br/>nginx: news / casino / files .example<br/>sshd on 22 and 443"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Routes |
|---|---|---|---|
| PC1 | eth0 | 10.0.10.10/24 | default via 10.0.10.1, DNS 10.0.10.1 |
| FW1 | eth0 / eth1 | 10.0.10.1/24, 10.255.1.2/30 | default via 10.255.1.1; `net.ipv4.ip_forward=1` |
| R1 | Gi2 / Gi1 / Lo0 | 10.255.1.1/30, 203.0.113.1/30, 10.0.0.1/32 | 10.0.10.0/24 via 10.255.1.2; default via 203.0.113.2 |
| INET | eth0 | 203.0.113.2/30 | `10.0.0.0/16 via 203.0.113.1` (lab shortcut instead of NAT) |

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| Device | File |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| FW1 nftables | [configs/final/FW1/nftables.conf](configs/final/FW1/nftables.conf) |
| FW1 Suricata rules | [configs/final/FW1/local.rules](configs/final/FW1/local.rules) |
| FW1 unbound | [configs/final/FW1/unbound-dns-layer.conf](configs/final/FW1/unbound-dns-layer.conf) |

## 8. Implementation Steps

**Task 1 — Routing baseline.** Apply R1.cfg, address the Linux hosts, enable forwarding on FW1
(`echo 'net.ipv4.ip_forward=1' | sudo tee /etc/sysctl.d/90-fw.conf && sudo sysctl --system`). From PC1
`ping 203.0.113.2` works before any policy.

**Task 2 — Test services on INET.** Create three name-based HTTPS sites and a download directory:

```bash
sudo apt-get install -y nginx openssl
for n in news casino files; do
  sudo openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj "/CN=$n.example" \
    -addext "subjectAltName=DNS:$n.example" -keyout /etc/ssl/private/$n.key -out /etc/ssl/certs/$n.pem
  printf 'server { listen 443 ssl; server_name %s.example; ssl_certificate /etc/ssl/certs/%s.pem; ssl_certificate_key /etc/ssl/private/%s.key; root /var/www/html; }\n' $n $n $n \
    | sudo tee /etc/nginx/sites-enabled/$n.conf
done
sudo mkdir -p /var/www/html/downloads && echo 'lab test file' | sudo tee /var/www/html/downloads/tool.txt
printf 'server { listen 80; server_name files.example; root /var/www/html; }\n' | sudo tee /etc/nginx/sites-enabled/files-http.conf
sudo systemctl restart nginx
sudo systemctl enable --now ssh
```

Task 6 also tests SSH on TCP 443 by moving nginx off that port temporarily.

**Task 3 — Protective DNS.** On FW1 `sudo apt-get install -y unbound`, copy
[unbound-dns-layer.conf](configs/final/FW1/unbound-dns-layer.conf) to `/etc/unbound/unbound.conf.d/`, run
`sudo unbound-checkconf` and restart unbound. From PC1:

```bash
dig +short news.example @10.0.10.1        # 203.0.113.2
dig malware.example @10.0.10.1            # status: NXDOMAIN
dig c2.malware.example @10.0.10.1         # NXDOMAIN
```

**Task 4 — Stateful policy and NFQUEUE.** Install the nftables file and load it: `sudo nft -f /etc/nftables.conf`.
Read the forward chain: DNS to anything but FW1 is dropped (DNS bypass), new flows from inside are allowed only for
TCP 22/80/443 and ICMP, and allowed flows are queued to NFQUEUE 0. From PC1: `dig @8.8.8.8 news.example` → timeout,
counter `fw1-dns-bypass` increases (`sudo nft list chain inet filter forward`).

**Task 5 — Suricata in IPS mode.**

```bash
sudo apt-get install -y suricata jq
sudo cp local.rules /etc/suricata/rules/local.rules
sudo cp /dev/null /etc/suricata/rules/lab-bad-files.sha256
```

Edit `/etc/suricata/suricata.yaml`: set `HOME_NET: "[10.0.10.0/24]"`, add `local.rules` under `rule-files:` (and
make `default-rule-path` point to `/etc/suricata/rules`), and under `nfq:` set `mode: accept`. Then:

```bash
sudo suricata -T -c /etc/suricata/suricata.yaml -v        # rules load, no errors
sudo systemctl stop suricata
sudo suricata -c /etc/suricata/suricata.yaml -q 0 -D      # inline on NFQUEUE 0
sudo tail -f /var/log/suricata/fast.log
```

**Task 6 — Test each NGFW function from PC1.**

| # | Test | Command | Expected |
|---|---|---|---|
| 1 | Normal browsing | `curl -sk https://news.example -o /dev/null -w '%{http_code}\n'` | `200` |
| 2 | App-ID on standard port | `ssh -o ConnectTimeout=5 user@203.0.113.2` | hangs/reset, sid 1000001 |
| 3 | App-ID on 443 | on INET `sudo systemctl stop nginx; sudo /usr/sbin/sshd -p 443`; PC1 `ssh -p 443 user@203.0.113.2` | blocked, sid 1000001 (compare with Lab 14-09) |
| 4 | Category by SNI | `curl -sk -m5 https://casino.example` | timeout/reset, sid 1000002 |
| 5 | SNI evasion attempt | `curl -sk -m5 --resolve news.example:443:203.0.113.2 https://news.example -H 'Host: casino.example'` | passes — SNI is news.example; discuss |
| 6 | URL path | `curl -s -m5 http://files.example/downloads/keygen.zip` | blocked, sid 1000003 |
| 7 | IPS signature | `curl -s -m5 "http://files.example/item?id=1%20UNION%20SELECT%20password"` | blocked, sid 1000004 |
| 8 | DNS layer | `dig malware.example` | NXDOMAIN; alert sid 1000006 |

Test 2 needs TCP 22 to be allowed by nftables (it is) so that Suricata — not nftables — makes the decision.

**Task 7 — File reputation.** On PC1 download `http://files.example/downloads/tool.txt` and compute its SHA-256
(`sha256sum`). Add the hash to `/etc/suricata/rules/lab-bad-files.sha256` on FW1, reload rules
(`sudo kill -USR2 $(pidof suricata)`), and download it again → alert sid 1000005 with the file name in `eve.json`.
File hashing needs `file-store`/file tracking enabled for HTTP (`libhtp` defaults) — check `fileinfo` events.

**Task 8 — Event analysis with jq.**

```bash
sudo jq -c 'select(.event_type=="alert") | {ts:.timestamp, src:.src_ip, dst:.dest_ip, app:.app_proto, sid:.alert.signature_id, act:.alert.action, msg:.alert.signature}' /var/log/suricata/eve.json | tail
sudo jq -c 'select(.event_type=="tls") | {src:.src_ip, sni:.tls.sni}' /var/log/suricata/eve.json | tail
sudo jq -r 'select(.event_type=="alert") | .alert.signature' /var/log/suricata/eve.json | sort | uniq -c | sort -rn
```

Produce a one-page report: top signatures, which host triggered them, and whether the action was `blocked`.

**Task 9 — Fail-open or fail-closed?** Stop Suricata (`sudo kill $(pidof suricata)`) and repeat tests 1 and 4.
With `bypass` in the queue statements, both succeed — inspection silently disappears. Remove `bypass` from the
nftables file, reload, and repeat: now all forwarded traffic stops. Write a recommendation (availability vs. security)
for the branch, including monitoring of the inspection process.

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `sudo nft list ruleset` | FW1 | Policy, DNS-bypass and queue counters |
| `sudo suricata -T -c /etc/suricata/suricata.yaml` | FW1 | Rule syntax and configuration valid |
| `sudo suricatasc -c iface-list` / `ps aux \| grep suricata` | FW1 | Suricata running in NFQ mode |
| `tail /var/log/suricata/fast.log` | FW1 | Alerts with `[Drop]` for blocked flows |
| `jq` queries on `eve.json` | FW1 | App protocol, SNI, action, file hashes |
| `sudo journalctl -u unbound` / `unbound-control stats_noreset` | FW1 | Queries and local-zone NXDOMAIN answers |
| `show ip access-lists EDGE-IN` | R1 | Only traffic to 10.0.10.0/24 enters from the Internet |

## 10. Expected Output

Representative output:

```text
12/15/2026-10:31:07.114502  [Drop] [**] [1:1000001:1] LAB APP-ID SSH to the Internet is not allowed [**] [Classification: (null)] [Priority: 3] {TCP} 10.0.10.10:50122 -> 203.0.113.2:443
12/15/2026-10:32:40.902215  [Drop] [**] [1:1000002:1] LAB URL-FILTER gambling category SNI [**] [Classification: (null)] [Priority: 3] {TCP} 10.0.10.10:50140 -> 203.0.113.2:443
12/15/2026-10:35:12.441876  [**] [1:1000006:1] LAB DNS query for blocked malware domain [**] [Classification: (null)] [Priority: 3] {UDP} 10.0.10.10:41823 -> 10.0.10.1:53
```

```text
{"ts":"2026-12-15T10:31:07.114502+0000","src":"10.0.10.10","dst":"203.0.113.2","app":"ssh","sid":1000001,"act":"blocked","msg":"LAB APP-ID SSH to the Internet is not allowed"}
{"ts":"2026-12-15T10:32:40.902215+0000","src":"10.0.10.10","dst":"203.0.113.2","app":"tls","sid":1000002,"act":"blocked","msg":"LAB URL-FILTER gambling category SNI"}
```

```text
$ dig malware.example @10.0.10.1 | grep status
;; ->>HEADER<<- opcode: QUERY, status: NXDOMAIN, id: 41823
```

## 11. Troubleshooting Scenarios

**Fault A — Rules load but nothing is ever dropped**

- *Break it:* start Suricata in IDS mode (`sudo suricata -c ... -i eth0`) instead of `-q 0`.
- *Symptoms:* `fast.log` shows the alerts but without `[Drop]`; casino.example still loads.
- *Diagnose:* `ps aux | grep suricata` (no `-q`), `eve.json` action `allowed`; nft queue counters increase while bypass keeps traffic flowing.
- *Fix:* run in NFQ mode; `drop` only acts inline.

**Fault B — All inside traffic stops after enabling inspection**

- *Break it:* remove `bypass` and start Suricata with `-q 1` (wrong queue number).
- *Symptoms:* every forwarded flow times out; DNS to FW1 also fails.
- *Diagnose:* `sudo nft list chain inet filter forward` — queue counters increase; `cat /proc/net/netfilter/nfnetlink_queue` shows no listener on queue 0.
- *Fix:* queue numbers must match; decide consciously about `bypass`.

**Fault C — Users bypass the protective DNS**

- *Break it:* delete the two `fw1-dns-bypass` rules and add `udp dport 53` to the allowed services.
- *Symptoms:* `dig @8.8.8.8 ...` works (in a lab with Internet access) and malware.example resolves through the public resolver.
- *Diagnose:* forward counters; unbound logs show no query from PC1.
- *Fix:* allow DNS only to the internal resolver; also block DoT (853) and consider DoH controls.

**Fault D — Rule for SNI never matches**

- *Break it:* change rule 1000002 to `content:"www.casino.example"; endswith;`.
- *Symptoms:* casino.example loads; no alert.
- *Diagnose:* `jq 'select(.event_type=="tls") | .tls.sni'` shows `casino.example`.
- *Fix:* write content matches from observed metadata; test with eve.json before deploying.

## 12. Final Solution

FW1 enforces a default-drop stateful policy, forces DNS through unbound (with NXDOMAIN for malware.example) and queues
every permitted flow to Suricata in inline mode. Suricata blocks SSH by protocol on any port, the gambling SNI,
a download path and an SQL-injection pattern, alerts on a known-bad file hash and DNS queries to the blocked domain.
R1 admits from the Internet only traffic to the inside prefix. Files: [R1](configs/final/R1.cfg) ·
[nftables.conf](configs/final/FW1/nftables.conf) · [local.rules](configs/final/FW1/local.rules) · [unbound](configs/final/FW1/unbound-dns-layer.conf).

## 13. Lessons Learned

- An NGFW is a stateful firewall plus inspection engines: application identification, IPS, URL/category, file/malware and DNS policies, all fed by threat intelligence.
- Application identification by protocol defeats "allowed port" evasion that a port-based firewall cannot see.
- SNI filtering works without decryption but sees only what the client declares; full content control needs TLS decryption with its own privacy and certificate trade-offs.
- Protective DNS is cheap and effective only when DNS bypass is blocked.
- Inline inspection must have a defined failure mode and monitoring.

> **ملاحظة:** الجدار الناري من الجيل التالي يتعرّف على التطبيق من البروتوكول وليس من رقم المنفذ، لذلك يُحجب SSH حتى لو استخدم المنفذ 443.

## 14. Cleanup and Reset

1. FW1: stop Suricata, `sudo nft flush ruleset`, restore `/etc/nftables.conf`, remove `local.rules`, the hash list and the unbound drop-in; restart unbound; set `net.ipv4.ip_forward=0` if the VM is reused (or revert the snapshot).
2. INET: remove the nginx site files and certificates, stop the extra sshd, restore `sshd_config`.
3. R1: `write erase` + `reload` without saving. GNS3: delete or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-11-open-source-ngfw-ips-dns-layer --replace`. CML: Stop → Wipe → Delete.
