# Lab 09-05 — Dual-Stack Edge Multi-Fault Recovery

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-09-05-edge-services-multifault` |
| Track / Module | CCNP ENARSI — [09 Infrastructure Services and Security](../../README.md) |
| Level | Advanced (lab.yaml `level`) |
| Difficulty | Expert |
| Estimated time | 210 minutes |
| Platforms | CML, GNS3, EVE-NG (IOSv 15.9(3)M, IOSvL2 15.2, Ubuntu) |
| Requirements | 2 × IOSv, 1 × IOSvL2, 2 × Ubuntu (free); 5 nodes, exactly the CML-Free limit |
| Exam mapping | ENARSI 300-410 v1.1 — 3.2.b, 3.2.c, 3.3, 3.4, 4.1.a, 4.1.b, 4.1.c, 4.4; ENCOR 350-401 v1.2 — 5.2.a, 5.2.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (3.x Infrastructure Security, 4.1 and 4.4 Infrastructure Services)

## 1. Objective

- Restore an enterprise edge with eleven interacting faults, in dependency order, writing a ticket record per fault.
- Read CoPP statistics per class and tell a mis-classification from a mis-sized police rate.
- Troubleshoot uRPF for IPv4 **and** IPv6 and an IPv6 edge filter that breaks neighbor discovery.
- Troubleshoot VTY IPv6 access classes, HTTPS vs HTTP exposure, SCP throughput and FTP-based configuration archiving.
- Troubleshoot DHCPv4 pool exhaustion behind a control-plane drop.
- Verify RA guard with a real rogue router advertisement, and explain how the IPv6 binding table supports the other
  first-hop security features.

## 2. Scenario

A security contractor "hardened" the edge router of a 60-person office on Friday. On Monday:

| Ticket | Reporter | Text |
|---|---|---|
| 1 | Users | "No network at all for laptops that were off over the weekend." |
| 2 | Users | "Laptops that kept an address can't reach any website over IPv4 or IPv6." |
| 3 | NOC | "IPv6 SSH to R1 from the NMS is refused; IPv4 SSH works but SCP backups crawl and fail." |
| 4 | Backup team | "The nightly FTP configuration archive is missing." |
| 5 | Security scan | "Port 80 open on R1, port 443 closed; our HTTPS poller fails." |
| 6 | Users (IPv6) | "Some laptops have no IPv6 at all, one shows a strange 2001:db8:bad:: address." |

## 3. Required Devices

| Device | Role | Image / software | Qty |
|---|---|---|---|
| ISP | Provider and Internet host | IOSv 15.9(3)M (CML-Free: IOL) | 1 |
| R1 | Dual-stack edge, CoPP, DHCP server | IOSv 15.9(3)M | 1 |
| SW1 | Access switch: DHCP snooping, RA guard, DHCPv6 guard | IOSvL2 15.2 (CML-Free: IOL-L2) | 1 |
| NMS | SSH/SCP/HTTPS client, FTP server (vsftpd), nmap | Ubuntu Server 22.04/24.04 (free) | 1 |
| HOST | User laptop; DHCP/SLAAC client; rogue-RA source with thc-ipv6 | Ubuntu 22.04/24.04 (free) | 1 |

On NMS: `sudo apt install vsftpd openssh-client curl nmap`, create user `labftp` with a lab-only password and set
`write_enable=YES` in `/etc/vsftpd.conf`. On HOST: `sudo apt install isc-dhcp-client thc-ipv6`.

## 4. Topology

```mermaid
flowchart LR
    ISP["ISP<br/>Lo0 198.51.100.1<br/>2001:db8:ffff:100::1"] -- "Gi0/0 203.0.113.0/30<br/>2001:db8:ffff:1::/64 Gi0/0" --- R1["R1<br/>uRPF v4/v6, EDGE-V6-IN<br/>CoPP PM-COPP<br/>DHCP pool USERS"]
    R1 -- "Gi0/1 trunk (VLAN 10, 99) Gi0/0" --- SW1["SW1<br/>snooping, RA guard"]
    SW1 -- "Gi0/1 VLAN 10" --- HOST["HOST<br/>DHCP + SLAAC"]
    SW1 -- "Gi0/2 VLAN 99" --- NMS["NMS<br/>10.0.99.10<br/>2001:db8:0:99::10<br/>vsftpd"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Notes |
|---|---|---|---|---|
| ISP | Lo0 | 198.51.100.1/32 | 2001:db8:ffff:100::1/128 | Internet host |
| ISP | Gi0/0 | 203.0.113.1/30 | 2001:db8:ffff:1::1/64 | |
| R1 | Gi0/0 | 203.0.113.2/30 | 2001:db8:ffff:1::2/64 | uRPF strict + allow-default, EDGE-V6-IN in |
| R1 | Gi0/1.10 | 10.0.10.1/24 | 2001:db8:0:10::1/64 | Users, DHCP server, SLAAC |
| R1 | Gi0/1.99 | 10.0.99.1/24 | 2001:db8:0:99::1/64 | Management, FTP source |
| R1 | Lo0 | 10.0.0.1/32 | 2001:db8::1/128 | |
| SW1 | Vlan99 | 10.0.99.2/24 | — | |
| NMS | eth0 | 10.0.99.10/24 | 2001:db8:0:99::10/64 | Static, gateway .1 / ::1 |
| HOST | eth0 | DHCP 10.0.10.11–254 | SLAAC 2001:db8:0:10::/64 | |

| CoPP class (order) | Matches | Police (bps) | Action |
|---|---|---|---|
| CM-COPP-UNDESIRED | Telnet, TFTP, SSDP (UDP 1900) | 8 000 | drop all |
| CM-COPP-DHCP | UDP 68 → 67 | 64 000 | transmit / drop |
| CM-COPP-MGMT | SSH/HTTPS from 10.0.99.0/24 and 2001:db8:0:99::/64, all TCP from NMS | 512 000 | transmit / drop |
| class-default | everything else punted | 256 000 | transmit / drop |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24, 2001:db8:0:10::/64 | R1 Gi0/1.10 | SW1 Gi0/1 (HOST), trunk Gi0/0 |
| 99 | MGMT | 10.0.99.0/24, 2001:db8:0:99::/64 | R1 Gi0/1.99 | SW1 Gi0/2 (NMS), trunk Gi0/0 |
| 666 | BLACKHOLE | — | — | SW1 Gi0/3 (shutdown) |

## 7. Configuration Files

| Device | Initial (faulty) | Final |
|---|---|---|
| ISP | [configs/initial/ISP.cfg](configs/initial/ISP.cfg) | [configs/final/ISP.cfg](configs/final/ISP.cfg) |
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Metadata: [lab.yaml](lab.yaml). Section 11 is the answer key.

## 8. Implementation Steps

Keep a ticket log: for every change write *symptom → evidence → root cause → fix → re-test*. Change one thing at a
time.

**Task 1 — Load and inventory.** Paste `configs/initial/`, generate the SSH key on R1
(`crypto key generate rsa modulus 2048 label R1-SSH`), address NMS statically, and on HOST run
`sudo dhclient -v eth0`. Then take a control-plane snapshot you can compare against later:

```text
R1# clear counters
R1# show policy-map control-plane
R1# show ip traffic | include RPF
R1# show ipv6 traffic | include RPF
```

**Task 2 — Ticket 1, layer 1: CoPP classification.** HOST gets no lease.

```text
R1# show policy-map control-plane class CM-COPP-UNDESIRED
R1# show ip access-lists COPP-UNDESIRED
R1# show ip dhcp server statistics
SW1# show ip dhcp snooping statistics
```

The DISCOVERs reach R1 (SW1 forwards them) but are counted in CM-COPP-UNDESIRED, which drops everything: someone
added `bootps` to the undesired ACL, and that class is evaluated before CM-COPP-DHCP. Remove the line (classes are
evaluated in order, first match wins). Re-run `dhclient`.

**Task 3 — Ticket 1, layer 2: pool exhaustion.**

```text
R1# debug ip dhcp server events
R1# show ip dhcp pool USERS
R1# show running-config | include excluded
```

The debug reports no address available: the excluded range covers the entire subnet. Exclude only .1–.10, release
and renew on HOST, check `show ip dhcp binding`. `undebug all`.

**Task 4 — Ticket 2: IPv4 and IPv6 Internet access.**

```text
HOST$ ping -c3 198.51.100.1 ; ping -6 -c3 2001:db8:ffff:100::1
R1# show ip interface GigabitEthernet0/0 | include verify|drops
R1# show ipv6 interface GigabitEthernet0/0 | include verify
R1# show ip traffic | include RPF
R1# show ipv6 traffic | include RPF
R1# show ipv6 access-list EDGE-V6-IN
R1# show ipv6 neighbors GigabitEthernet0/0
```

Two IPv4/IPv6 uRPF faults (both strict without `allow-default`, so every Internet source fails the check) and one
IPv6 filter fault: EDGE-V6-IN ends with an explicit `deny ipv6 any any log` and has no NS/NA permits, so once R1's
neighbor entry for the ISP expires, NA replies are dropped and the entry stays `INCMP`. Fix uRPF first (add
`allow-default` for both families), then insert `permit icmp any any nd-ns` and `permit icmp any any nd-na` at the
top of EDGE-V6-IN (`ipv6 access-list EDGE-V6-IN` → `sequence 5 permit icmp any any nd-ns` and `sequence 6 permit icmp any any nd-na`).
Verify that the filter still blocks a new inbound connection: from ISP, `ssh -l netadmin 2001:db8:0:10::<HOST>` must
fail and the deny line count.

**Task 5 — Ticket 3, part 1: IPv6 VTY access class.**

```text
NMS$ ssh netadmin@2001:db8:0:99::1        ! refused
R1# show ipv6 access-list MGMT-V6
R1# show running-config | section line vty
```

The deny counter rises: the permit line references 2001:db8:0:9::/64. Correct it to 2001:db8:0:99::/64.

**Task 6 — Ticket 3, part 2: SCP throughput and CoPP sizing.**

```text
NMS$ time scp -O netadmin@10.0.99.1:system:running-config ./r1.cfg
R1# show policy-map control-plane class CM-COPP-MGMT
```

The MGMT class shows a large `exceeded` count growing during the copy: 8 kb/s cannot carry an SSH bulk transfer, so
TCP keeps retransmitting. Size the class from measurement: run the copy with the class temporarily set to transmit on
exceed (`police 512000 conform-action transmit exceed-action transmit`), read the peak 5-minute offered rate, and set
a rate above it with headroom (512 kb/s in the final config) with `exceed-action drop`.

**Task 7 — Ticket 4: FTP archive.**

```text
R1# write memory
R1# show archive
R1# debug ip ftp
R1# copy running-config ftp://10.0.99.10/R1-manual.cfg
NMS$ sudo tail /var/log/vsftpd.log
```

R1 logs in as `anonymous` (no `ip ftp username`), vsftpd answers `530 Login incorrect`. Configure
`ip ftp username labftp` (the password is already configured — replace the placeholder with the lab password you
created on NMS), repeat, and confirm the archive file appears in `~labftp`. `undebug all`.

**Task 8 — Ticket 5: HTTP vs HTTPS.**

```text
NMS$ nmap -Pn -p 22,23,80,443 10.0.99.1
R1# show ip http server status | include server status
R1# show ip http server secure status | include status
```

Disable the HTTP server, enable the HTTPS server (it reuses local authentication and the MGMT-V4 access class), then
`curl -k -u netadmin https://10.0.99.1/level/15/exec/-/show/version/CR`. Re-run nmap: only 22 and 443 open (23 is
also dropped by CoPP CM-COPP-UNDESIRED before the VTY even sees it — check the class counter).

**Task 9 — Ticket 6: RA guard.**

```text
HOST$ ip -6 addr show eth0 ; ip -6 route
SW1# show ipv6 nd raguard policy RA-ROUTER
SW1# show ipv6 nd raguard policy RA-HOST
SW1# show running-config interface GigabitEthernet0/0
R1# show ipv6 interface GigabitEthernet0/1.10 | include RA|advertis
```

The trunk to R1 carries the *host* policy (R1's RAs are dropped, so HOST has no SLAAC address and no default
route), and HOST's port has no policy at all. Prove the second problem before fixing it:
`sudo atk6-fake_router6 eth0 2001:db8:bad::/64` on HOST, then `show ipv6 routers` on R1 lists HOST's link-local
address on Gi0/1.10. Attach RA-ROUTER to Gi0/0 and RA-HOST to Gi0/1, repeat the attack and confirm R1 no longer sees
the rogue router while HOST regains its 2001:db8:0:10::/64 address.

**Task 10 — Binding table (describe and observe).** RA guard and DHCPv6 guard act on message types; ND inspection
and IPv6 source guard act on addresses and need a binding table built from ND and DHCPv6 snooping. On IOS 15.2 look
at `show ipv6 neighbors binding` (on Catalyst 9000 / IOS XE: `show device-tracking database`). Explain in your log
which entries you would expect for HOST and NMS and what IPv6 source guard would do to a packet from
2001:db8:bad::1 sent on Gi0/1. If your image does not list bindings, record the IOS XE commands as the answer.

## 9. Verification

| Command | Device | Expected result / what it proves |
|---|---|---|
| `show policy-map control-plane` | R1 | DHCP class counting conformed packets; UNDESIRED no DHCP; MGMT no exceeds during SCP |
| `show ip dhcp binding` | R1 | HOST lease in 10.0.10.11–254 |
| `ping 198.51.100.1` / `ping -6 2001:db8:ffff:100::1` | HOST | Both succeed |
| `show ip interface Gi0/0 \| include verify` | R1 | `reachable-via RX, allow default` |
| `show ipv6 interface Gi0/0 \| include verify` | R1 | IPv6 uRPF with allow default |
| `show ipv6 access-list EDGE-V6-IN` | R1 | ND lines matching; final deny counting unsolicited inbound traffic |
| `ssh netadmin@2001:db8:0:99::1` | NMS | Login succeeds |
| `scp -O ...running-config` | NMS | Completes in seconds |
| `show archive` and `ls ~labftp` | R1 / NMS | Archive file present on FTP |
| `nmap -p 22,23,80,443 10.0.99.1` | NMS | 22 and 443 open, 80 and 23 closed/filtered |
| `show ipv6 routers` during rogue RA | R1 | No entry from HOST |
| `ip -6 addr` | HOST | Global SLAAC address in 2001:db8:0:10::/64 only |

## 10. Expected Output

Representative output after the repair.

```text
R1# show policy-map control-plane
 Control Plane
  Service-policy input: PM-COPP
    Class-map: CM-COPP-UNDESIRED (match-all)
      14 packets, 896 bytes
      Match: access-group name COPP-UNDESIRED
      police: cir 8000 bps, bc 1500 bytes
        conformed 14 packets, 896 bytes; actions: drop
        exceeded 0 packets, 0 bytes; actions: drop
    Class-map: CM-COPP-DHCP (match-all)
      4 packets, 1368 bytes
      Match: access-group name COPP-DHCP
      police: cir 64000 bps, bc 2000 bytes
        conformed 4 packets, 1368 bytes; actions: transmit
    Class-map: CM-COPP-MGMT (match-any)
      2210 packets, 168544 bytes
      police: cir 512000 bps, bc 16000 bytes
        conformed 2210 packets, 168544 bytes; actions: transmit
        exceeded 0 packets, 0 bytes; actions: drop
```

Before Task 6 the MGMT class showed, during one SCP transfer:

```text
      police: cir 8000 bps, bc 1500 bytes
        conformed 312 packets, 24118 bytes; actions: transmit
        exceeded 1475 packets, 112006 bytes; actions: drop
```

```text
R1# debug ip ftp
FTP: 220 (vsFTPd 3.0.5)
FTP: ---> USER anonymous
FTP: 331 Please specify the password.
FTP: ---> PASS *****
FTP: 530 Login incorrect.
```

```text
NMS$ nmap -Pn -p 22,23,80,443 10.0.99.1
PORT    STATE    SERVICE
22/tcp  open     ssh
23/tcp  filtered telnet
80/tcp  closed   http
443/tcp open     https
```

## 11. Troubleshooting Scenarios

Answer key for `configs/initial` (fix order in brackets).

| # | Device | Fault | Topic | Evidence | Fix |
|---|---|---|---|---|---|
| 1 [1] | R1 | COPP-UNDESIRED contains `permit udp any any eq bootps` | 3.3, 4.4 | UNDESIRED class counts DISCOVERs | Remove the line |
| 2 [2] | R1 | `ip dhcp excluded-address 10.0.10.1 10.0.10.254` | 4.4 | `debug ip dhcp server events`: no address available | Exclude .1–.10 |
| 3 [3] | R1 | IPv4 uRPF without `allow-default` | 3.2.c | `unicast RPF` drops | `allow-default` |
| 4 [3] | R1 | IPv6 uRPF without `allow-default` | 3.2.c | IPv6 RPF drops | `allow-default` |
| 5 [4] | R1 | EDGE-V6-IN without ND permits | 3.2.b | ISP neighbor `INCMP`; deny log shows ICMPv6 type 136 | Permit nd-ns/nd-na first |
| 6 [5] | R1 | MGMT-V6 permits 2001:db8:0:9::/64 | 4.1.a, 3.2.b | IPv6 SSH refused, deny counter | 2001:db8:0:99::/64 |
| 7 [6] | R1 | CM-COPP-MGMT police 8000 | 3.3, 4.1.b | Exceeded drops during SCP | 512 kb/s after measurement |
| 8 [7] | R1 | No `ip ftp username` | 4.1.c | `530 Login incorrect` for anonymous | `ip ftp username labftp` |
| 9 [8] | R1 | `ip http server`, `no ip http secure-server` | 4.1.b | nmap 80 open / 443 closed | Swap |
| 10 [9] | SW1 | RA-HOST attached to the trunk to R1 | 3.4 | HOST no SLAAC, R1 RAs dropped | RA-ROUTER on Gi0/0 |
| 11 [9] | SW1 | No RA guard policy on HOST port | 3.4 | Rogue RA visible on R1 (`show ipv6 routers`) | RA-HOST on Gi0/1 |

**Dependency notes.** Faults 1 and 2 stack (fixing only one changes nothing for users). Fault 5 is time-dependent:
it appears only after the neighbor cache entry expires, so test IPv6 again after `clear ipv6 neighbors`. Fault 7 is
not a classification error — the class matches correctly; its rate is wrong. Faults 10 and 11 together produce
the "strange 2001:db8:bad:: address" symptom once someone runs a rogue RA.

## 12. Final Solution

R1 classifies punted traffic in four CoPP classes (undesired dropped, DHCP 64 kb/s, management 512 kb/s, default
256 kb/s), runs strict uRPF with `allow-default` for IPv4 and IPv6 on the single-homed edge and an IPv6 edge filter
that permits ND and returning traffic only; it is managed from VLAN 99 over SSH (IPv4 and IPv6 access classes),
HTTPS and SCP, archives its configuration to FTP as `labftp`, and hands out 10.0.10.11–254. SW1 trusts only the
trunk for DHCP and RAs. Final configs: [ISP](configs/final/ISP.cfg) · [R1](configs/final/R1.cfg) ·
[SW1](configs/final/SW1.cfg).

## 13. Lessons Learned

- CoPP classes are first-match: a broad "undesired" class placed first can silently eat a critical protocol.
- Distinguish a classification fault (wrong class counts) from a sizing fault (right class, exceeded drops).
- uRPF and IPv6 filters must be checked for both address families; ND must be permitted explicitly.
- Some faults only appear after a timer (neighbor cache, lease time) — re-test after clearing state.
- FTP clients on IOS default to anonymous; TFTP has no login at all; SCP depends on AAA.
- Every security control needs a negative test (nmap, rogue RA, SSH from outside) as part of the fix.

> **ملاحظة:** في CoPP تُقيَّم الفئات بالترتيب، وأول تطابق هو الذي يُطبَّق؛ فئة "غير مرغوب" عامة في البداية قد تُسقط بروتوكولاً حيوياً مثل DHCP.

## 14. Cleanup and Reset

Stop the rogue-RA tool on HOST (Ctrl+C, then `pgrep -a atk6` must be empty) and release the leases
(`sudo dhclient -r eth0`). On NMS delete the archive files and, if the VM is reused, the `labftp` user
(`sudo deluser --remove-home labftp`). On R1 `undebug all`, `clear ip dhcp binding *`, delete the RSA key if you want
to repeat Task 1 (`crypto key zeroize rsa R1-SSH`). To repeat, `write erase` + `reload` (SW1: also
`delete vlan.dat`) and paste `configs/initial/`; otherwise stop, wipe and delete the CML lab (GNS3/EVE-NG: delete the
project).
