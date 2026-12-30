# Lab 03-02 — Security Zones, Device Placement, Attack Surface, Failure Modes and Secure Remote Access

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-03-02-zones-placement-secure-access` |
| Track / Module | Security — CompTIA Security+ — [03 Security Architecture](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | One Ubuntu Server 24.04 VM (VirtualBox, Hyper-V, VMware Workstation) — all zones are network namespaces; optional extra VMs for WireGuard and SSH |
| Requirements | Ubuntu Server 24.04 LTS (free) with nftables, iproute2, Python 3, netcat-openbsd; optional wireguard-tools and openssh-server |
| Exam mapping | CompTIA Security+ SY0-801 — 3.2 (3.2.a, 3.2.b, 3.2.c, 3.2.e) |
| Validation status | `zones_lab.sh` (up/test/failopen/failclosed) with `configs/fw-zones.nft` was executed in network namespaces on Ubuntu 24.04 while writing the lab — that output is real. `sshd -t` passed for `sshd-sftp-only.conf`. WireGuard (no kernel module in the writing environment) and the SSH bastion steps are static review |

## 1. Objective

- Place devices in **security zones** (outside, DMZ, inside users, server zone, management, VPN) and enforce the
  zone policy on a firewall (3.2.a).
- Measure the **attack surface** from each zone and reduce it (an exposed admin panel, SSH on every host) (3.2.a).
- Observe **failure modes**: a firewall that **fails open** forwards everything; one that **fails closed** stops
  everything — and notice what still remains exposed (3.2.e).
- Configure secure **remote access** with a **VPN** (WireGuard **tunneling**, split tunnel), **out-of-band
  management** through a bastion, secure **file transfer** (chrooted SFTP), and **user management/least privilege**
  (3.2.c).
- Apply simple **Zero Trust** checks: user authentication by key, device inventory before a VPN peer is added,
  application-level access rules (3.2.b).

## 2. Scenario

A small company has a flat network: the web server, database and staff PCs share one subnet and the database
answers anyone. You redesign it into zones on a Linux firewall FW01, place each device, cut the attack surface,
decide how the firewall should fail, and give staff and partners secure remote access.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| LAB01 | Ubuntu Server 24.04 VM, 2 GB | Hosts six namespaces: fw, inet, web, db, user, mgmt | Yes |
| LT01 (optional) | Linux VM with wireguard-tools and an SSH client | Remote laptop | Yes |

## 4. Topology

```mermaid
flowchart LR
    I["inet 203.0.113.50<br/>(Internet)"] -- "o-out 203.0.113.1" --> F["FW01 (ns fw)<br/>nftables zones"]
    F -- "o-dmz 10.0.50.1" --> W["web 10.0.50.10<br/>DMZ: 80/443 (8080 admin!)"]
    F -- "o-srv 10.0.100.1" --> D["db 10.0.100.20<br/>server zone: 5432"]
    F -- "o-usr 10.0.10.1" --> U["user 10.0.10.50<br/>inside"]
    F -- "o-mgt 10.0.99.1" --> M["mgmt 10.0.99.10<br/>bastion 10.0.99.5"]
    L["LT01 laptop<br/>wg0 10.0.200.42"] -. "WireGuard udp/51820" .-> F
```

## 5. IP Addressing Table

| Namespace / device | Interface | IPv4 | Zone |
|---|---|---|---|
| fw | o-out / o-dmz / o-srv / o-usr / o-mgt | 203.0.113.1, 10.0.50.1, 10.0.100.1, 10.0.10.1, 10.0.99.1 | Firewall |
| inet | eth0 | 203.0.113.50/24 | Outside |
| web | eth0 | 10.0.50.10/24 | DMZ |
| db | eth0 | 10.0.100.20/24 | Server |
| user | eth0 | 10.0.10.50/24 | Inside |
| mgmt | eth0 | 10.0.99.10/24 | Management |
| LT01 (VPN) | wg0 | 10.0.200.42/32 | VPN |

## 6. VLAN Table

Not applicable in the namespace build (each zone is its own veth link). On switches, each zone would be a VLAN:
DMZ 50, users 10, servers 100, management 99.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/fw-zones.nft](configs/fw-zones.nft) | Zone policy (forward) and firewall self-protection (input) |
| [scripts/zones_lab.sh](scripts/zones_lab.sh), [scripts/listen.py](scripts/listen.py) | Builds the namespaces and service stand-ins; tests reachability; simulates failure modes |
| [configs/wg0-server.conf](configs/wg0-server.conf), [configs/wg0-laptop.conf](configs/wg0-laptop.conf) | WireGuard remote access (placeholders for keys) |
| [configs/ssh_config-bastion](configs/ssh_config-bastion) | ProxyJump through the management bastion |
| [configs/sshd-sftp-only.conf](configs/sshd-sftp-only.conf) | Chrooted SFTP for partners |

## 8. Implementation Steps

**Task 1 — Design.** Before building, write the zone matrix (who may talk to whom, on which port). Place: web
server in the DMZ (Internet-facing), database in the server zone (only the web server talks to it), staff PCs
inside, admin access only from management. Compare with the comments in `configs/fw-zones.nft`.

**Task 2 — Build and test.**

```bash
sudo bash scripts/zones_lab.sh up
sudo bash scripts/zones_lab.sh test
```

**Task 3 — Attack surface.** The DMZ web host also listens on 8080 (admin panel) and 22. From `inet`, only 443 is
open; from `web`, the database's SSH is closed. List every listening service per host
(`sudo ip netns exec web ss -tlnp`) and decide for each: needed? from which zone? Removing a listener reduces the
attack surface even if the firewall already blocks it (defense in depth).

**Task 4 — Failure modes.**

```bash
sudo bash scripts/zones_lab.sh failopen     # rules flushed, forwarding on
sudo bash scripts/zones_lab.sh down && sudo bash scripts/zones_lab.sh up
sudo bash scripts/zones_lab.sh failclosed   # rules flushed, forwarding off
```

Fail open keeps business running and exposes everything; fail closed protects data but stops service. Note that
in the fail-closed run the firewall's **own** SSH answers from the Internet: the input chain's protection was
flushed too. Decide per device: an inline IPS for the payment network might fail closed; a monitoring tap must
never block traffic; a door lock on a fire exit must fail open (safety).

**Task 5 — Remote access VPN (optional VM).** Install `wireguard-tools` on FW01 and LT01, generate a key pair on
each (`umask 077; wg genkey | tee private.key | wg pubkey > public.key`), put the keys into
`configs/wg0-server.conf` / `wg0-laptop.conf` in place of `CHANGE_ME_LAB_ONLY`, and `wg-quick up wg0`. Before
adding a peer, check the laptop is in the device inventory and managed (Zero Trust: device management, health). The
laptop uses a **split tunnel** (only 10.0.50.0/24 and 10.0.100.0/24); discuss when a full tunnel is required.

**Task 6 — Out-of-band management and file transfer.** Admins use `ssh db` with `configs/ssh_config-bastion`
(ProxyJump through 10.0.99.5); servers accept SSH only from the management zone. Partners upload with SFTP only:

```bash
sudo groupadd sftp-partners; sudo useradd -G sftp-partners -s /usr/sbin/nologin partner1
sudo install -d -o root -m 755 /srv/sftp/partner1; sudo install -d -o partner1 /srv/sftp/partner1/upload
sudo install -m 644 configs/sshd-sftp-only.conf /etc/ssh/sshd_config.d/ && sudo sshd -t && sudo systemctl reload ssh
```

`partner1` gets no shell, no tunnels, and sees only its chroot (least privilege). End-to-end encrypted messaging
(Signal-protocol apps) is the equivalent for conversations: the provider relays but cannot read.

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Test matrix matches section 10 (only intended flows open) | `zones_lab.sh test` |
| 2 | Each listener is justified or removed | `ss -tlnp` per namespace |
| 3 | You explain both failure-mode outputs and the exposed firewall SSH | `failopen`, `failclosed` |
| 4 | (VM) `wg show` shows the peer handshake; only split-tunnel routes are installed | `wg show`, `ip route` |
| 5 | `ssh db` works only via the bastion; `sftp partner1@web` works, `ssh partner1@web` gives no shell | Client tests |

## 10. Expected Output

Real output (network namespaces, Ubuntu 24.04):

```text
$ sudo bash scripts/zones_lab.sh test
FROM   -> TO:PORT                RESULT
inet   -> 10.0.50.10:443         open
inet   -> 10.0.50.10:8080        closed
inet   -> 10.0.100.20:5432       closed
web    -> 10.0.100.20:5432       open
web    -> 10.0.100.20:22         closed
user   -> 10.0.50.10:443         open
user   -> 10.0.100.20:5432       closed
mgmt   -> 10.0.100.20:22         open
inet   -> 203.0.113.1:22         closed
mgmt   -> 10.0.99.1:22           open

$ sudo bash scripts/zones_lab.sh failopen
firewall rules gone, kernel forwards everything (fail open)
FROM   -> TO:PORT                RESULT
inet   -> 10.0.50.10:443         open
inet   -> 10.0.50.10:8080        open
inet   -> 10.0.100.20:5432       open
web    -> 10.0.100.20:5432       open
web    -> 10.0.100.20:22         open
user   -> 10.0.50.10:443         open
user   -> 10.0.100.20:5432       open
mgmt   -> 10.0.100.20:22         open
inet   -> 203.0.113.1:22         open
mgmt   -> 10.0.99.1:22           open

$ sudo bash scripts/zones_lab.sh failclosed
firewall rules gone, forwarding disabled (fail closed)
FROM   -> TO:PORT                RESULT
inet   -> 10.0.50.10:443         closed
inet   -> 10.0.50.10:8080        closed
inet   -> 10.0.100.20:5432       closed
web    -> 10.0.100.20:5432       closed
web    -> 10.0.100.20:22         closed
user   -> 10.0.50.10:443         closed
user   -> 10.0.100.20:5432       closed
mgmt   -> 10.0.100.20:22         closed
inet   -> 203.0.113.1:22         open
mgmt   -> 10.0.99.1:22           open
```

Representative WireGuard status:

```text
$ sudo wg show
interface: wg0
  listening port: 51820
peer: Xc2…=
  allowed ips: 10.0.200.42/32
  latest handshake: 12 seconds ago
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause and fix |
|---|---|---|---|---|
| T1 | Change the DMZ rule to `tcp dport { 80, 443, 8080 }` | Admin panel reachable from the Internet | `zones_lab.sh test` | Attack surface widened by one port; publish only what the business needs |
| T2 | Put `iifname "o-dmz" oifname "o-srv" accept` (no port/host) | Compromised web host can reach every server port | test `web -> db:22` | Overly broad inter-zone rule; restrict to db:5432 |
| T3 | Set the forward policy to `accept` | Everything forwarded that no drop rule matches | `nft list chain inet fw forward` | Fail-open default; use `policy drop` |
| T4 | Laptop `AllowedIPs = 0.0.0.0/0` without DNS/NAT on FW01 | Internet stops working on the laptop | `ip route`, `wg show` | Full tunnel needs FW01 to route/NAT Internet traffic; or use split tunnel |
| T5 | Omit `ChrootDirectory` ownership (directory owned by partner1) | SFTP login fails: `bad ownership or modes for chroot directory` | `journalctl -u ssh` | Chroot path must be root-owned and not group/world writable |

## 12. Final Solution

[configs/fw-zones.nft](configs/fw-zones.nft) enforces: Internet → DMZ 80/443; DMZ → db 5432; users → DMZ and
Internet; management → everything; VPN → web and bastion; firewall management only from the management zone; default
drop (fail closed). The admin panel and unnecessary SSH listeners are removed from the DMZ host. Remote access uses
WireGuard split tunnel for inventory-registered laptops, admin access through the bastion, partner uploads through
chrooted SFTP.

## 13. Lessons Learned

- Placement follows exposure: Internet-facing services in a DMZ, data behind them, management separate.
- Attack surface = listeners × reachability; reduce both.
- Choose fail-open or fail-closed per device from the CIA priority and safety — and protect the control plane.
- Remote access combines encryption (tunnel), authentication, device trust and least-privilege reachability.

## 14. Cleanup and Reset

```bash
sudo bash scripts/zones_lab.sh down
sudo wg-quick down wg0 2>/dev/null; sudo rm -f /etc/wireguard/wg0.conf
sudo rm -f /etc/ssh/sshd_config.d/sftp-only.conf && sudo systemctl reload ssh
sudo userdel partner1; sudo groupdel sftp-partners; sudo rm -rf /srv/sftp
```
