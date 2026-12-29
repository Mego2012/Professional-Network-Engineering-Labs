# Lab 02-01 — TCP/IP Protocol Weaknesses in a Packet Capture

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-02-01-tcpip-vulnerabilities-capture` |
| Track / Module | Security — CCST Cybersecurity — [02 Basic Network Security Concepts](../../README.md) |
| Level | 1 Fundamentals — see each protocol's weakness with your own eyes |
| Difficulty | Beginner |
| Estimated time | 150 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation (GNS3 optional) |
| Requirements | Ubuntu Server 24.04 (SRV1: dnsmasq, nginx), Ubuntu Desktop 24.04 (CL1), Kali Linux (KALI1: tshark/Wireshark, hping3) — all free |
| Exam mapping | CCST Cybersecurity 100-160 — 2.1 |
| Validation status | Static review — commands follow Ubuntu 24.04 / Kali package defaults; output representative |

> **Legal and ethics:** the SYN flood and the sniffing in this lab target only your own VMs on an isolated internal
> network with no route to any other network. Flooding or sniffing other people's networks is illegal.

## 1. Objective

- Capture and read the seven protocols named in objective 2.1 — **TCP, UDP, HTTP, ARP, ICMP, DHCP, DNS** — and point
  to the field that each one *trusts without checking*.
- See cleartext credentials in **HTTP** and understand why Base64 is not encryption.
- Run a small **SYN flood** against your own server and compare the result with **SYN cookies** off and on.
- Fill a worksheet: protocol → normal purpose → weakness → example attack → mitigation.

## 2. Scenario

You have joined the IT team of a small firm as a junior technician. Your manager wants you to understand "what the
network actually says" before you touch any security device. You build a three-machine lab, capture each protocol
while you use it normally, and write a one-page worksheet that the team will use for onboarding.

## 3. Required Devices

| Device | Role | Image / packages | vCPU / RAM | Qty |
|---|---|---|---|---|
| SRV1 | DHCP + DNS (dnsmasq), web server (nginx) | Ubuntu Server 24.04 LTS | 1 / 1 GB | 1 |
| CL1 | Normal user PC (DHCP client) | Ubuntu Desktop 24.04 | 2 / 2 GB | 1 |
| KALI1 | Capture and test host | Kali Linux (tshark, Wireshark, hping3, curl) | 2 / 2 GB | 1 |
| LAB-LAN | Isolated network | VirtualBox internal network `lablan` (KALI1 adapter: *Promiscuous Mode: Allow All*) | — | 1 |

All free. With *Promiscuous Mode: Allow All*, VirtualBox delivers the other VMs' unicast frames to KALI1, like a hub
or a switch SPAN port.

## 4. Topology

```mermaid
flowchart LR
    SRV1["SRV1<br/>eth0 10.10.10.10/24 (static)<br/>dnsmasq DHCP/DNS, nginx :80"] --- LAN(("LAB-LAN<br/>10.10.10.0/24"))
    CL1["CL1<br/>eth0 DHCP 10.10.10.100-150"] --- LAN
    KALI1["KALI1<br/>eth0 10.10.10.50/24 (static)<br/>tshark, hping3"] --- LAN
```

There is no router: `10.10.10.1` is handed out as gateway only so you can see a failing ARP for it.

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| SRV1 | eth0 | 10.10.10.10/24 static | DHCP/DNS server, web server |
| CL1 | eth0 | DHCP (10.10.10.100–150) | User PC |
| KALI1 | eth0 | 10.10.10.50/24 static | Capture host |

## 6. VLAN Table

Not applicable — one flat isolated LAN; VLAN segmentation starts in Lab 02-02.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/dnsmasq-lab.conf](configs/dnsmasq-lab.conf) | DHCP pool, DNS names, query and DHCP logging on SRV1 |
| [configs/99-lab-syncookies.conf](configs/99-lab-syncookies.conf) | SYN cookies, redirect and reverse-path settings for task 6 |
| [scripts/protocol-tour.sh](scripts/protocol-tour.sh) | Captures one protocol per step and prints the revealing fields |

## 8. Implementation Steps

### Task 1 — Build SRV1

```bash
sudo apt install -y dnsmasq nginx apache2-utils
sudo sed -i 's/^#\?DNSStubListener=.*/DNSStubListener=no/' /etc/systemd/resolved.conf && sudo systemctl restart systemd-resolved
sudo cp dnsmasq-lab.conf /etc/dnsmasq.d/lab.conf && sudo systemctl restart dnsmasq
sudo htpasswd -c /etc/nginx/.htpasswd student        # prompts for a lab-only password
# add inside the default server block:  location /private { auth_basic "Lab"; auth_basic_user_file /etc/nginx/.htpasswd; }
sudo mkdir -p /var/www/html/private && echo "internal page" | sudo tee /var/www/html/private/index.html
sudo nginx -t && sudo systemctl reload nginx
```

### Task 2 — DHCP: who may hand out addresses?

On KALI1: `sudo ./protocol-tour.sh eth0 dhcp`. On CL1: `sudo dhclient -r eth0 && sudo dhclient -v eth0` (or
reconnect in the GUI). Identify **Discover, Offer, Request, ACK** and the router and DNS options. Question for the
worksheet: *what in these packets proves that the Offer came from the real server?* (Answer: nothing.)

### Task 3 — ARP and ICMP

KALI1: `sudo ./protocol-tour.sh eth0 arp` while CL1 runs `ping -c 3 10.10.10.10`, `ping -c 2 10.10.10.1` and
`ip neigh`. Note the **request** (broadcast "who has") and the **reply** (unicast "is at"), and that the gateway
10.10.10.1 never answers. Then `sudo ./protocol-tour.sh eth0 icmp` with `ping -c 3 -s 1000 10.10.10.10` and
`traceroute -I 10.10.10.10` from CL1: echo request type 8, reply type 0, data length.

### Task 4 — DNS and UDP

KALI1: `sudo ./protocol-tour.sh eth0 dns`; CL1: `dig intranet.lab.example.com`, `dig srv1.lab.example.com`,
`dig nonexistent.lab.example.com`. Each answer is matched to its question only by the 16-bit **transaction ID** and the
UDP port — note them. Then `sudo ./protocol-tour.sh eth0 udp` while KALI1 sends one datagram with a **forged source**:
`sudo hping3 --udp -p 9999 -a 10.10.10.123 -c 1 10.10.10.10`. The capture shows a packet "from" an address that does
not exist.

### Task 5 — TCP and HTTP

KALI1: `sudo ./protocol-tour.sh eth0 http`; CL1: `curl -u student http://10.10.10.10/private/` (type the password).
The `http.authorization` field shows `Basic c3R1ZGVudDo…`; decode it on KALI1 with
`echo '<value>' | base64 -d` — the password appears. Repeat with `sudo ./protocol-tour.sh eth0 tcp` and identify
SYN, SYN-ACK, ACK, the FIN/ACK teardown and the raw sequence numbers.

### Task 6 — SYN flood against your own server

1. SRV1: `sudo sysctl -w net.ipv4.tcp_syncookies=0`; open a second terminal with
   `watch -n1 "ss -Htan state syn-recv | wc -l"`.
2. KALI1: `sudo ./protocol-tour.sh eth0 synflood &` then
   `sudo timeout 20 hping3 -S -p 80 --flood --rand-source 10.10.10.10`.
3. During the flood, CL1 runs `curl -m 5 -s -o /dev/null -w '%{http_code} %{time_total}\n' http://10.10.10.10/`
   a few times. Record failures/time-outs and the `syn-recv` count.
4. SRV1: `sudo cp 99-lab-syncookies.conf /etc/sysctl.d/ && sudo sysctl --system`; repeat steps 2–3. Check
   `sudo dmesg | grep -i "SYN flooding"` and `nstat -az TcpExtSyncookiesSent`.

### Task 7 — Worksheet

Complete the table (one row per protocol): purpose, what it trusts, attack, evidence you captured, mitigation. Use
Module 02 §1 to check yourself.

## 9. Verification

| Check | Command / evidence | Proves |
|---|---|---|
| DHCP DORA | `captures/dhcp.pcap` shows 4 message types, router 10.10.10.1, DNS 10.10.10.10 | DHCP offers are unauthenticated |
| ARP | `captures/arp.pcap` request + reply, `ip neigh` on CL1 | ARP mapping learned from any reply |
| DNS | `captures/dns.pcap` query/answer pairs with the same `dns.id` | Only an ID and a port protect the answer |
| UDP spoof | `captures/udp.pcap` source 10.10.10.123 | UDP source is not verified |
| HTTP | Decoded `Authorization` header | Cleartext credentials |
| SYN flood | `syn-recv` count and `curl` results with cookies off vs on | SYN cookies keep the service answering |

### Success criteria (measurable)

- [ ] Seven captures exist in `captures/` and each shows the fields printed by `protocol-tour.sh`.
- [ ] You recovered the HTTP password from the capture and recorded why HTTPS prevents it.
- [ ] With cookies **off**, at least one `curl` from CL1 timed out or slowed down during the flood; with cookies
      **on**, all `curl` attempts returned `200`. (On a fast host the difference may be small — record what you saw.)
- [ ] Worksheet complete: 7 rows × 5 columns.

## 10. Expected Output

Representative output (addresses and IDs will differ):

```text
== dhcp: fields that matter
08:00:27:aa:10:01  1                                    (Discover)
08:00:27:aa:10:10  2  10.10.10.117  10.10.10.1  10.10.10.10   (Offer)
08:00:27:aa:10:01  3                                    (Request)
08:00:27:aa:10:10  5  10.10.10.117  10.10.10.1  10.10.10.10   (ACK)

== dns: fields that matter
10.10.10.117   0x5c2e   intranet.lab.example.com
10.10.10.10    0x5c2e   intranet.lab.example.com   10.10.10.10

== http: fields that matter
10.10.10.117   GET   /private/   Basic c3R1ZGVudDo...   (decodes to student:<your lab password>)
```

```text
SRV1$ ss -Htan state syn-recv | wc -l          # during the flood, cookies off
256
SRV1$ sudo dmesg | grep -i "SYN flooding"      # cookies on
TCP: request_sock_TCP: Possible SYN flooding on port 80. Sending cookies.  Check SNMP counters.
```

## 11. Troubleshooting Scenarios

**Fault 1 — dnsmasq does not start: "failed to create listening socket for port 53: Address already in use".**
Cause: `systemd-resolved` still listens on 127.0.0.53:53. Fix: `DNSStubListener=no` and restart resolved (task 1);
check with `sudo ss -ulpn | grep :53`.

**Fault 2 — KALI1 sees only its own traffic and broadcasts.** Cause: promiscuous mode is not allowed on the virtual
adapter (switches and VirtualBox deliver unicast only to the destination). Fix: adapter setting *Allow All* (VM powered
off), or capture on SRV1/CL1 instead. Lesson: on a switched network an attacker needs ARP poisoning or a SPAN port to
see other hosts' traffic — that is why Lab 02-06 matters.

**Fault 3 — CL1 gets a 169.254.x.x address.** Cause: no DHCP Offer (dnsmasq stopped, `interface=` wrong). Diagnose with
the DHCP capture: Discovers without Offers. Fix: `sudo journalctl -u dnsmasq` and correct the interface name.

**Fault 4 — `hping3: Operation not permitted`.** Raw packets need root: run with `sudo`.

## 12. Final Solution

SRV1 provides DHCP, DNS and an HTTP site with Basic authentication; captures of all seven protocols show what each one
trusts (DHCP and ARP: the first/any answer; DNS: an ID and a port; UDP: the source address; HTTP: nothing — it is
cleartext; TCP: state reserved on the first SYN). SYN cookies are enabled persistently with redirect and reverse-path
hardening in `/etc/sysctl.d/99-lab-syncookies.conf`. The worksheet maps each weakness to a mitigation used later in
the module.

## 13. Lessons Learned

- Most TCP/IP weaknesses come from one design choice: *trust the packet*. Every mitigation adds a check (snooping,
  inspection, cookies, signatures, encryption).
- Encoding (Base64) is not encryption; only TLS protects HTTP credentials.
- Captures are the ground truth for troubleshooting and for security — learn the display filters now.
- A switched network hides other hosts' unicast traffic, but not broadcasts (ARP, DHCP) — those are seen by everyone.

## 14. Cleanup and Reset

1. SRV1: `sudo systemctl disable --now dnsmasq`, restore `DNSStubListener=yes`, `sudo rm /etc/dnsmasq.d/lab.conf
   /etc/nginx/.htpasswd`, keep or remove `/etc/sysctl.d/99-lab-syncookies.conf` (keeping it is good practice).
2. KALI1: `rm -rf captures/` once your worksheet is complete; set the adapter back to *Promiscuous Mode: Deny*.
3. Or revert the three VMs to their pre-lab snapshots.
