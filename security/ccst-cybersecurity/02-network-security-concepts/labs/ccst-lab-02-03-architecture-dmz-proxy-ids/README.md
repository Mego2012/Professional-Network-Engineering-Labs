# Lab 02-03 — Security Architecture: DMZ, Proxy Server and IDS

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-02-03-architecture-dmz-proxy-ids` |
| Track / Module | Security — CCST Cybersecurity — [02 Basic Network Security Concepts](../../README.md) |
| Level | 1 Fundamentals — build each infrastructure building block once and see what it does |
| Difficulty | Beginner |
| Estimated time | 180 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation, GNS3 |
| Requirements | Ubuntu Server 24.04 (FW1 with nftables, squid, suricata; WEB1 with nginx), Ubuntu Desktop (CL1), Kali or Ubuntu (INET1) — all free |
| Exam mapping | CCST Cybersecurity 100-160 — 2.3 |
| Validation status | Static review. **Executed here:** `nft -c -f configs/nftables-fw1.conf` (syntax check passed). Squid and Suricata configuration not executed |

> **Ethics:** the scan and the test requests come from INET1, a VM you own, towards your own FW1 and WEB1 on an
> isolated lab network.

## 1. Objective

- Build a **three-legged firewall** architecture with an Internet zone, a **DMZ** and an internal LAN, and write the
  zone policy as nftables rules (default deny, stateful return traffic, DNAT for the published server).
- Run a **forward proxy** (Squid) that is the only way for users to browse, with a block list and an access log.
- Run an **IDS** (Suricata) on the firewall's outside and DMZ interfaces with four custom rules, and read its alerts.
- Explain the difference between **IDS and IPS**, and between a **forward and a reverse proxy**, using what you built.
- Relate the design to **virtualisation** and **cloud** with a short worksheet (shared responsibility).

## 2. Scenario

A start-up wants to host its public website itself. The owner asks: "Can the web server sit on the office LAN?" You
show why not by building the standard alternative: the web server goes into a DMZ behind a firewall, users browse
through a logging proxy, and an IDS watches what arrives from the Internet. At the end you answer the owner's second
question: "What changes if we move the website to the cloud?"

## 3. Required Devices

| Device | Role | Image / packages | vCPU / RAM | NICs | Qty |
|---|---|---|---|---|---|
| FW1 | Firewall, NAT, proxy, IDS | Ubuntu Server 24.04 (`nftables`, `squid`, `suricata`) | 2 / 3 GB | 3 | 1 |
| WEB1 | Published web server in the DMZ | Ubuntu Server 24.04 (`nginx`) | 1 / 1 GB | 1 | 1 |
| CL1 | Office user | Ubuntu Desktop 24.04 (`curl`, browser) | 2 / 2 GB | 1 | 1 |
| INET1 | "Internet" client / tester | Kali Linux or Ubuntu (`nmap`, `curl`) | 1 / 2 GB | 1 | 1 |

Three VirtualBox internal networks: `lab-wan`, `lab-dmz`, `lab-lan`. Suricata needs about 1–2 GB RAM on FW1.

## 4. Topology

```mermaid
flowchart LR
    INET1["INET1 (Internet)<br/>203.0.113.50/24"] --- W(("lab-wan<br/>203.0.113.0/24"))
    W -- "wan0 203.0.113.1 + .10 (DNAT)" --- FW1["FW1<br/>nftables + Squid :3128<br/>Suricata on wan0, dmz0"]
    FW1 -- "dmz0 172.16.50.1" --- D(("lab-dmz<br/>172.16.50.0/24"))
    D --- WEB1["WEB1 nginx<br/>172.16.50.10"]
    FW1 -- "lan0 10.10.10.1" --- L(("lab-lan<br/>10.10.10.0/24"))
    L --- CL1["CL1<br/>10.10.10.21<br/>proxy 10.10.10.1:3128"]
```

### Zone policy

| From \ To | Internet | DMZ | LAN | FW1 itself |
|---|---|---|---|---|
| Internet | — | TCP 80/443 to WEB1 (via DNAT 203.0.113.10) | deny | deny (ping rate-limited) |
| DMZ | via proxy only (updates) | — | **deny + log** | proxy 3128 |
| LAN | DNS, NTP; web via proxy | TCP 22/80/443 to WEB1 | — | SSH, proxy 3128 |

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| FW1 | wan0 | 203.0.113.1/24, 203.0.113.10/24 | — | Outside; .10 is the public web address |
| FW1 | dmz0 | 172.16.50.1/24 | — | DMZ gateway |
| FW1 | lan0 | 10.10.10.1/24 | — | LAN gateway, proxy |
| WEB1 | eth0 | 172.16.50.10/24 | 172.16.50.1 | Web server |
| CL1 | eth0 | 10.10.10.21/24 | 10.10.10.1 | User |
| INET1 | eth0 | 203.0.113.50/24 | — | Internet client |

## 6. VLAN Table

Not applicable — the three zones are separate virtual networks, one NIC each on FW1. VLAN-based zones are built on a
switch in Lab 02-07.

## 7. Configuration Files

| File | Where | Purpose |
|---|---|---|
| [configs/fw1-netplan.yaml](configs/fw1-netplan.yaml) | FW1 | Stable interface names wan0/dmz0/lan0 and addresses |
| [configs/nftables-fw1.conf](configs/nftables-fw1.conf) | FW1 | Zone policy, DNAT, masquerade |
| [configs/squid-lab.conf](configs/squid-lab.conf) | FW1 | Forward proxy: who may use it, block list |
| [configs/suricata-vars.yaml](configs/suricata-vars.yaml) | FW1 | HOME_NET, capture interfaces, rule files |
| [configs/suricata-local.rules](configs/suricata-local.rules) | FW1 | Four lab detection rules |
| [configs/virtualization-cloud-worksheet.md](configs/virtualization-cloud-worksheet.md) | — | Virtualisation and cloud questions |

## 8. Implementation Steps

### Task 1 — Interfaces and routing on FW1

Copy `fw1-netplan.yaml` to `/etc/netplan/60-fw1.yaml`, put in your MAC addresses, `sudo netplan apply`, then enable
routing: `echo 'net.ipv4.ip_forward=1' | sudo tee /etc/sysctl.d/90-forward.conf && sudo sysctl --system`.
Set WEB1 and CL1 addresses and gateways as in section 5.

### Task 2 — Before the firewall: the flat-network problem

With no rules loaded, from INET1: `nmap -Pn 172.16.50.10 10.10.10.21` (add a route on INET1:
`sudo ip route add 10.10.10.0/24 via 203.0.113.1; sudo ip route add 172.16.50.0/24 via 203.0.113.1`). Everything is
reachable — including the user PC. Write down what is exposed.

### Task 3 — Load the zone policy

```bash
sudo cp nftables-fw1.conf /etc/nftables.conf
sudo nft -c -f /etc/nftables.conf && sudo systemctl enable --now nftables && sudo nft -f /etc/nftables.conf
sudo nft list ruleset | less
```

Repeat the INET1 scan: only `203.0.113.10:80/443` answer (and they reach WEB1 through DNAT). Remove INET1's extra
routes — a real Internet host would only know the public address.

### Task 4 — WEB1 in the DMZ

`sudo apt install -y nginx` on WEB1 (temporarily allow DMZ → Internet for apt, or use the proxy after task 5:
`echo 'Acquire::http::Proxy "http://172.16.50.1:3128";' | sudo tee /etc/apt/apt.conf.d/90proxy`). From INET1:
`curl -I http://203.0.113.10/`. From WEB1, try to reach CL1 (`nc -zv -w2 10.10.10.21 22`) — dropped and logged
(`sudo journalctl -k | grep FW1-DMZ-TO-LAN` on FW1). This is the point of a DMZ: a compromised WEB1 cannot reach
the LAN.

### Task 5 — Forward proxy for users

```bash
sudo apt install -y squid
sudo cp squid-lab.conf /etc/squid/conf.d/lab.conf && sudo squid -k parse && sudo systemctl restart squid
```

On CL1: `curl -I http://203.0.113.50/` (direct) fails — the forward chain does not allow LAN web traffic.
`curl -I -x http://10.10.10.1:3128 http://203.0.113.50/` (start `sudo python3 -m http.server 80` on INET1 first)
works. `curl -x http://10.10.10.1:3128 http://www.blocked.example/` returns `403 Forbidden` from Squid. On FW1:
`sudo tail /var/log/squid/access.log` — every request with client IP, URL and result.

### Task 6 — IDS

```bash
sudo apt install -y suricata
sudo cp suricata-local.rules /etc/suricata/rules/local.rules
# edit /etc/suricata/suricata.yaml as shown in configs/suricata-vars.yaml
sudo suricata -T -c /etc/suricata/suricata.yaml -v && sudo systemctl restart suricata
sudo tail -f /var/log/suricata/fast.log
```

From INET1 trigger each rule: `ping -c 2 203.0.113.10`, `nc -zv 203.0.113.1 22`, `curl http://203.0.113.10/admin`,
`sudo nmap -sS -p 1-200 203.0.113.10`. Each produces a line in `fast.log` (and a JSON record in `eve.json`).
Note that the SSH attempt is **alerted but already dropped** by nftables — an IDS reports, it does not decide.

### Task 7 — IDS vs IPS, forward vs reverse proxy, cloud

Answer in your notes, using your lab: (1) Where would an IPS sit, and what would happen to `curl /admin`? (2) Squid
here is a forward proxy; what would a reverse proxy in front of WEB1 add? (3) Complete
[configs/virtualization-cloud-worksheet.md](configs/virtualization-cloud-worksheet.md).

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Ruleset loaded | `sudo nft list ruleset` | Three chains with `policy drop` on input/forward, DNAT and masquerade |
| Exposure | `nmap -Pn 203.0.113.10` from INET1 | Only 80/443 open |
| DMZ isolation | `nc -zv -w2 10.10.10.21 22` from WEB1 | Timeout; `FW1-DMZ-TO-LAN` in kernel log |
| Proxy enforced | `curl -I http://203.0.113.50/` from CL1 | Fails directly, works with `-x` |
| Block list | `curl -x … http://www.blocked.example/` | `HTTP/1.1 403 Forbidden` |
| Proxy log | `/var/log/squid/access.log` | Client IP 10.10.10.21, URL, `TCP_DENIED/403` |
| IDS | `/var/log/suricata/fast.log` | Four `LAB` alerts with sids 9000001–9000004 |

### Success criteria (measurable)

- [ ] INET1 sees exactly 2 open TCP ports on 203.0.113.10 and none on the LAN.
- [ ] 0 successful connections from WEB1 to the LAN; drop counter > 0.
- [ ] 100 % of CL1 web requests appear in the Squid access log; the blocked domain returns 403.
- [ ] All 4 lab IDS rules fire at least once.
- [ ] Worksheet complete.

## 10. Expected Output

Representative output:

```text
FW1$ sudo nft list chain inet filter forward
table inet filter {
        chain forward {
                type filter hook forward priority filter; policy drop;
                ct state established,related accept
                ct state invalid drop
                iifname "wan0" oifname "dmz0" ip daddr 172.16.50.10 tcp dport { 80, 443 } accept
                ...
                iifname "dmz0" oifname "lan0" log prefix "FW1-DMZ-TO-LAN " counter packets 3 bytes 180 drop
        }
}
```

```text
FW1$ sudo tail -3 /var/log/squid/access.log
1767001234.512     12 10.10.10.21 TCP_MISS/200 412 HEAD http://203.0.113.50/ - HIER_DIRECT/203.0.113.50 text/html
1767001240.877      0 10.10.10.21 TCP_DENIED/403 3921 GET http://www.blocked.example/ - HIER_NONE/- text/html
```

```text
FW1$ sudo tail -4 /var/log/suricata/fast.log
12/29/2026-10:15:02.114  [**] [1:9000001:1] LAB ICMP echo from outside [**] [Classification: Misc activity] [Priority: 3] {ICMP} 203.0.113.50:8 -> 203.0.113.10:0
12/29/2026-10:15:09.630  [**] [1:9000002:1] LAB SSH connection attempt from outside [**] ... {TCP} 203.0.113.50:40122 -> 203.0.113.1:22
12/29/2026-10:15:15.201  [**] [1:9000003:1] LAB HTTP request for /admin on a published server [**] ... {TCP} 203.0.113.50:40130 -> 203.0.113.10:80
12/29/2026-10:15:31.448  [**] [1:9000004:1] LAB possible SYN port scan [**] ... {TCP} 203.0.113.50:51544 -> 203.0.113.10:113
```

## 11. Troubleshooting Scenarios

**Fault 1 — the web server is unreachable from INET1 although DNAT exists.** Break it: remove `203.0.113.10/24` from
wan0. Symptom: `curl` times out; `ip neigh` on INET1 shows `FAILED` for .10. Cause: nobody answers ARP for the public
address. Fix: add the address (or a proxy-ARP entry).

**Fault 2 — after `nft -f`, SSH to FW1 from CL1 hangs.** Break it: delete the `ct state established,related accept`
line in `input`. Cause: replies to FW1's own outbound traffic and the return half of sessions are dropped — a stateful
firewall needs that rule. Fix: restore it (keep a console open whenever you change firewall rules).

**Fault 3 — Suricata starts but no alerts appear.** Break it: set `HOME_NET: "[192.168.0.0/16]"`. Cause: the rules
match `$EXTERNAL_NET -> $HOME_NET`; with the wrong HOME_NET nothing matches. Diagnose: `suricata -T` passes (syntax is
fine), `eve.json` shows flows but no alerts. Fix: correct HOME_NET.

**Fault 4 — `squid -k parse` reports `FATAL: Bungled … http_port`.** Cause: Squid tries to bind an address the host
does not have (typo in `http_port 10.10.10.1:3128`). Fix: match the interface address.

## 12. Final Solution

FW1 enforces the zone policy with nftables (default drop, stateful, DNAT of 203.0.113.10:80/443 to WEB1, masquerade
outbound), forces user web traffic through Squid with logging and a block list, and runs Suricata on wan0 and dmz0
with four local rules. WEB1 in the DMZ is reachable from the Internet on web ports only and cannot open connections
into the LAN.

## 13. Lessons Learned

- A DMZ limits the blast radius of the most exposed server; the "DMZ → LAN deny" rule is the most important line.
- A forward proxy gives one controlled, logged exit for web traffic; a reverse proxy protects servers instead.
- An IDS sees and reports — including attacks the firewall already blocked; an IPS would sit inline and drop.
- In the cloud the same zones become VPCs/subnets and security groups, but the customer still owns the rules.

## 14. Cleanup and Reset

1. FW1: `sudo systemctl disable --now nftables suricata squid`, `sudo nft flush ruleset`, remove
   `/etc/squid/conf.d/lab.conf`, `/etc/suricata/rules/local.rules` and `/etc/netplan/60-fw1.yaml`.
2. WEB1: remove `/etc/apt/apt.conf.d/90proxy`. INET1: stop the Python web server, remove added routes.
3. Keep FW1 and WEB1 if you continue with Lab 02-10 (IPS and honeypot reuse this topology); otherwise revert all VMs
   to their pre-lab snapshots.
