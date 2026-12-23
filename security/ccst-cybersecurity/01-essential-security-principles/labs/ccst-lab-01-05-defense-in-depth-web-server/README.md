# Lab 01-05 — Defense-in-Depth for a Small Web Server

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-01-05-defense-in-depth-web-server` |
| Track / Module | Security — CCST Cybersecurity — [01 Essential Security Principles](../../README.md) |
| Level | 2 Intermediate — several hosts, several layers, each proven against a real attack vector |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | VirtualBox, Hyper-V, KVM, VMware Workstation (GNS3 optional) |
| Requirements | Ubuntu Server 24.04 ×2, Ubuntu Desktop 24.04, Kali Linux — all free; 6 GB RAM |
| Exam mapping | CCST Cybersecurity 100-160 — 1.1, 1.2 |
| Validation status | Static review — `configs/nftables-fw1.conf` passed `nft -c` (nftables 1.0.9) on the author's machine; the lab was not executed end to end |

## 1. Objective

- Build a **threat model** that lists, per **attack vector**, the threat, an example **exploit**, the **CIA**
  principle at risk and the control.
- Apply **defense-in-depth**: perimeter firewall, host hardening, application controls, encryption in transit and
  backups — each an independent layer.
- Test each layer against a threat from objective 1.2: **password guessing by a botnet-style attacker**, a short
  **SYN-flood DoS**, **MITM/sniffing** of cleartext HTTP, and **ransomware-style destruction** of web content
  (simulated by deleting files and restoring them).
- Show that when one layer is removed the next one still limits the damage.

## 2. Scenario

`www.example.com` is a small company's brochure site with an admin page. Last month the server's logs showed
thousands of SSH login attempts from many addresses, a short outage during a "traffic spike", and a contractor
accidentally deleted the web root. The owner wants "real security, not just one firewall rule". You design and
prove a layered setup.

> **Legal and ethics:** password guessing (`hydra`) and SYN flooding (`hping3`) are illegal against systems you do
> not own. Run them only from TESTER against WEB1/FW1 on the isolated lab networks, for seconds, not minutes. The
> wordlist is a ten-line file you write yourself. The defensive lesson is the point: rate limits, lockouts and
> key-only SSH make these attacks fail.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| FW1 | Perimeter router/firewall (3 NICs) | Ubuntu Server 24.04, `nftables` | 1 |
| WEB1 | DMZ web server | Ubuntu Server 24.04, `nginx`, `fail2ban`, `restic` | 1 |
| TESTER | Outside attacker/tester | Kali Linux (`nmap`, `hydra`, `hping3`, `curl`, `tshark`) | 1 |
| ADMIN1 | Administrator workstation | Ubuntu Desktop 24.04 | 1 |
| NET-OUT / NET-DMZ / NET-MGMT | Three isolated networks | VirtualBox internal networks | 3 |

## 4. Topology

```mermaid
flowchart LR
    T["TESTER (Kali)<br/>eth0 203.0.113.50/24<br/>gw 203.0.113.1"] --- O["NET-OUT<br/>203.0.113.0/24<br/>(simulated Internet)"]
    O --- FW["FW1 nftables<br/>eth0 203.0.113.1<br/>eth1 172.16.50.1<br/>eth2 10.10.99.1"]
    FW --- D["NET-DMZ<br/>172.16.50.0/24"]
    D --- W["WEB1 nginx<br/>eth0 172.16.50.10/24<br/>www.example.com"]
    FW --- M["NET-MGMT<br/>10.10.99.0/24"]
    M --- A["ADMIN1<br/>eth0 10.10.99.21/24"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| FW1 | eth0 | 203.0.113.1/24 | — | Outside (RFC 5737 documentation space as "Internet") |
| FW1 | eth1 | 172.16.50.1/24 | — | DMZ |
| FW1 | eth2 | 10.10.99.1/24 | — | Management |
| WEB1 | eth0 | 172.16.50.10/24 | 172.16.50.1 | Web server |
| TESTER | eth0 | 203.0.113.50/24 | 203.0.113.1 | Outside tester |
| ADMIN1 | eth0 | 10.10.99.21/24 | 10.10.99.1 | Administrator |

FW1 routes between the three networks (`net.ipv4.ip_forward=1`); no NAT is needed because every network is a lab
network. Add `172.16.50.10 www.example.com` to `/etc/hosts` on TESTER and ADMIN1.

## 6. VLAN Table

Not applicable — the three zones are separate virtual networks (one NIC each on FW1). Lab 02-07 builds the same
zones with VLANs.

## 7. Configuration Files

- [configs/threat-model.csv](configs/threat-model.csv) — starting threat model (extend it).
- [configs/nftables-fw1.conf](configs/nftables-fw1.conf) — perimeter firewall with rate limiting.
- [configs/nginx-www.conf](configs/nginx-www.conf) — TLS, security headers, request limits, admin restriction.
- [configs/sshd-hardening.conf](configs/sshd-hardening.conf), [configs/fail2ban-jail.local](configs/fail2ban-jail.local) — host layer.

## 8. Implementation Steps

### Task 1 — Baseline: everything open (record the "before")

1. Configure addresses and enable forwarding on FW1 (`sysctl -w net.ipv4.ip_forward=1`, persist in
   `/etc/sysctl.d/99-lab.conf`). FW1 has **no** rules yet.
2. On WEB1 install `nginx` and leave the default site on port 80; allow SSH password login.
3. From TESTER: `nmap -sV -p- 172.16.50.10 -oN before.txt` and `curl -I http://www.example.com/`.

### Task 2 — Threat model (deliverable D1)

Complete `configs/threat-model.csv` with at least two more rows (for example *insider with admin access* and
*IoT/printer in the DMZ*). For each row, name the attacker type and reason (botnet operator — money; hacktivist —
ideology; insider — revenge or error).

### Task 3 — Layer 1: perimeter firewall

```bash
sudo cp nftables-fw1.conf /etc/nftables.conf
sudo nft -c -f /etc/nftables.conf && sudo systemctl enable --now nftables
sudo nft list ruleset
```

### Task 4 — Layer 2: host hardening on WEB1

```bash
sudo groupadd webadmins && sudo usermod -aG webadmins <your-admin-user>
# copy your ADMIN1 key first:  ssh-copy-id <admin>@172.16.50.10  (from ADMIN1)
sudo cp sshd-hardening.conf /etc/ssh/sshd_config.d/50-hardening.conf && sudo sshd -t && sudo systemctl reload ssh
sudo apt install -y fail2ban && sudo cp fail2ban-jail.local /etc/fail2ban/jail.local && sudo systemctl restart fail2ban
sudo ufw default deny incoming && sudo ufw allow 80,443/tcp && sudo ufw allow from 10.10.99.0/24 to any port 22 proto tcp && sudo ufw enable
sudo sysctl -w net.ipv4.tcp_syncookies=1
sudo apt install -y unattended-upgrades
```

### Task 5 — Layer 3: application and data in transit

```bash
sudo mkdir -p /etc/ssl/lab /var/www/www/admin
sudo openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 90 \
  -keyout /etc/ssl/lab/www.key -out /etc/ssl/lab/www.crt -subj "/CN=www.example.com" \
  -addext "subjectAltName=DNS:www.example.com"
echo '<h1>Example Co</h1>' | sudo tee /var/www/www/index.html
echo 'admin area' | sudo tee /var/www/www/admin/index.html
sudo cp nginx-www.conf /etc/nginx/sites-available/www
sudo ln -sf /etc/nginx/sites-available/www /etc/nginx/sites-enabled/www && sudo rm -f /etc/nginx/sites-enabled/default
sudo nginx -t && sudo systemctl reload nginx
```

(Lab 01-07 replaces the self-signed certificate with one from a lab CA.)

### Task 6 — Test: password guessing (remote-access vector)

On TESTER create `lab-words.txt` with ten made-up passwords, then:

```bash
hydra -l admin -P lab-words.txt -t 4 ssh://172.16.50.10      # from the Internet side
```

Expected: no connection (FW1 drops). Repeat from ADMIN1 (install `hydra` there temporarily): the server refuses
passwords entirely (`publickey` only), and fail2ban bans ADMIN1 after five failures — check with
`sudo fail2ban-client status sshd` then `sudo fail2ban-client set sshd unbanip 10.10.99.21`.

### Task 7 — Test: web attack surface

```bash
nmap -sV -p- 172.16.50.10 -oN after.txt
curl -kI https://www.example.com/            # no nginx version, HSTS present
curl -k -o /dev/null -w '%{http_code}\n' https://www.example.com/admin/    # 403 from the Internet
curl -I http://www.example.com/              # 301 to https
```

### Task 8 — Test: short SYN flood (availability)

On FW1 watch the dynamic `web_new` meter and the drop log: `watch -n1 'sudo nft list ruleset | grep -A5 web_new'`
and `journalctl -kf | grep FW1`. On TESTER for
**ten seconds**:

```bash
sudo timeout 10 hping3 -S -p 443 -i u1000 172.16.50.10
```

During the burst run `curl -k https://www.example.com/` from ADMIN1 and from a second TESTER terminal. Record which
layer dropped what (FW1 meter, SYN cookies counter `nstat -az TcpExtSyncookiesSent` on WEB1).

### Task 9 — Test: ransomware-style loss and recovery (data layer)

```bash
# On WEB1: back up the web root to a separate disk/host (lab: a second virtual disk mounted at /backup)
sudo apt install -y restic
sudo restic init --repo /backup/restic-www            # prompts for a repository password
sudo restic --repo /backup/restic-www backup /var/www/www
# Simulate destruction of availability and integrity (harmless: deletes lab content only)
sudo rm -rf /var/www/www/*
curl -k -o /dev/null -w '%{http_code}\n' https://www.example.com/   # 403/404 - site broken
sudo restic --repo /backup/restic-www restore latest --target /
```

Note: a backup on the same server can be encrypted by real ransomware too — write in D1 why the copy must be
offline or immutable.

### Task 10 — Remove one layer

Flush FW1 (`sudo nft flush ruleset`) and repeat Task 6 from TESTER. SSH is now reachable from the Internet side —
but key-only authentication and fail2ban still stop the guessing. Restore FW1 afterwards
(`sudo systemctl restart nftables`).

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| Perimeter | `nmap -p 22,80,443 172.16.50.10` from TESTER | 22 filtered, 80/443 open |
| Firewall rules | `sudo nft list ruleset` on FW1 | Policies `drop`; rate-limit meter present |
| SSH layer | `ssh -o PubkeyAuthentication=no admin@172.16.50.10` from ADMIN1 | `Permission denied (publickey)` |
| fail2ban | `sudo fail2ban-client status sshd` | ADMIN1 listed as banned after Task 6 |
| TLS / headers | `curl -kI https://www.example.com/` | `Server: nginx` without version, `Strict-Transport-Security` |
| Admin page | `curl -k … /admin/` from TESTER | `403` |
| DoS | Site reachable during the 10-second burst; drop counters increased | Rate limits and SYN cookies protect availability |
| Backup | `restic snapshots` and restored `index.html` | Data layer restores availability and integrity |

## 10. Expected Output

```text
$ nmap -p 22,80,443 172.16.50.10      # from TESTER, after Task 3
PORT    STATE    SERVICE
22/tcp  filtered ssh
80/tcp  open     http
443/tcp open     https
```

```text
$ sudo fail2ban-client status sshd
Status for the jail: sshd
|- Filter
|  |- Currently failed: 0
|  |- Total failed:     6
|  `- Journal matches:  _SYSTEMD_UNIT=sshd.service + _COMM=sshd
`- Actions
   |- Currently banned: 1
   |- Total banned:     1
   `- Banned IP list:   10.10.99.21
```

On Ubuntu 24.04 the systemd unit is `ssh.service`; if fail2ban shows no matches, see Fault 2.

```text
$ curl -kI https://www.example.com/
HTTP/1.1 200 OK
Server: nginx
Strict-Transport-Security: max-age=31536000
X-Content-Type-Options: nosniff
X-Frame-Options: DENY
```

## 11. Troubleshooting Scenarios

**Fault 1 — Site unreachable from TESTER after Task 3.** Break it: remove the `ct state established,related
accept` line from the forward chain. Symptom: SYN reaches WEB1 but replies are dropped. Diagnose:
`sudo nft list ruleset`, `journalctl -k | grep FW1-FWD-DROP`, `tcpdump -ni eth1` on FW1. Fix: put the stateful
rule back at the top. Lesson: stateful firewalls allow return traffic through connection tracking.

**Fault 2 — fail2ban never bans.** Symptom: `Total failed: 0` although hydra ran. Diagnose:
`sudo fail2ban-client get sshd journalmatch` and `journalctl -u ssh -n 20`. Root cause: the journal match uses
`sshd.service` while Ubuntu 24.04 logs under `ssh.service`. Fix: add
`journalmatch = _SYSTEMD_UNIT=ssh.service + _COMM=sshd` to the `[sshd]` jail (verify against your fail2ban
version), restart fail2ban.

**Fault 3 — Locked yourself out with fail2ban.** Diagnose on the console: `sudo fail2ban-client status sshd`.
Fix: `unbanip`, and add `ignoreip = 10.10.99.21` for a break-glass admin host if policy allows.

## 12. Final Solution

FW1 forwards only HTTP/HTTPS from the Internet (rate-limited per source) and SSH only from management; WEB1 accepts
SSH keys only from the `webadmins` group, bans guessers with fail2ban, enables SYN cookies and automatic updates,
serves HTTPS only with HSTS and hides its version, restricts `/admin` to management, and has a tested restic
backup. The threat model D1 links every control to an attack vector, a CIA principle and a passed test. Configs:
[configs/](configs/).

## 13. Lessons Learned

- Defense-in-depth is proven by removing a layer: in Task 10 the host still resisted the attack.
- Each attack vector needs its own control; a firewall does nothing for a deleted web root.
- Availability is protected by rate limits, SYN cookies and capacity — and by backups.
- Logs (nftables, fail2ban, nginx) turn controls into evidence.

## 14. Cleanup and Reset

- On TESTER/ADMIN1 delete `lab-words.txt`, `before.txt`, `after.txt`; uninstall hydra from ADMIN1.
- On WEB1: `sudo fail2ban-client unban --all`; delete `/backup/restic-www` if you do not need it.
- Revert FW1, WEB1, TESTER and ADMIN1 to their snapshots, or keep FW1/WEB1 for Lab 01-07 and 01-10.
