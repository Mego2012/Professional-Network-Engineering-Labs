# Lab 09-02 — Secure Device Management from a Clean Start

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-09-02-device-management-access` |
| Track / Module | CCNP ENARSI — [09 Infrastructure Services and Security](../../README.md) |
| Level | Fundamentals (lab.yaml `level`) |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | CML, GNS3, EVE-NG (IOSv 15.9(3)M, Ubuntu, Linux host) |
| Requirements | 2 × IOSv, Ubuntu Server (free), small Linux host (free); 4 nodes, fits CML-Free |
| Exam mapping | ENARSI 300-410 v1.1 — 4.1.a, 4.1.b, 4.1.c, 3.2.b; ENCOR 350-401 v1.2 — 5.1.a, 5.2.a |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (4.1 Troubleshoot device management; 3.2.b IPv6 traffic filter)

## 1. Objective

- Configure console and VTY lines with local AAA, timeouts, an IPv4 and an IPv6 access class and SSH-only transport.
- Enable SSH version 2 with a named 2048-bit RSA key, brute-force protection, and verify it from a Linux client.
- Replace HTTP with HTTPS, authenticate it locally and restrict it to the management subnet.
- Copy files with SCP (router as server) and with TFTP and FTP (router as client), using the correct source interface.
- Archive the configuration automatically to TFTP on every `write memory`.
- Write and apply an IPv6 traffic filter that blocks users from the management plane without breaking neighbor discovery.

## 2. Scenario

A new branch router R1 arrives with an empty configuration. The security baseline says: only the management
segment 10.0.99.0/24 / 2001:db8:0:99::/64 may manage network devices, over encrypted protocols only; the console
must time out; configuration backups must be taken automatically; and users on the LAN must not even be able to
open a TCP connection to the management plane over IPv6 (the IPv4 side is enforced by the VTY access class and by
a separate firewall). You configure R1 from the console and prove every control with a positive and a negative test.

## 3. Required Devices

| Device | Role | Image / software | Qty |
|---|---|---|---|
| R1 | Router being hardened | IOSv 15.9(3)M (CML-Free: IOL) | 1 |
| R2 | Remote router, used as an *unauthorised* SSH client | IOSv 15.9(3)M | 1 |
| MGMT | Management station: SSH/SCP client, curl, TFTP and FTP server | Ubuntu Server 22.04/24.04 (free) | 1 |
| USER | User host for negative tests | Alpine or Ubuntu Linux (free) | 1 |

Install on MGMT: `sudo apt install openssh-client curl tftpd-hpa vsftpd`. On USER: `openssh-client curl`
(`apk add openssh-client curl` on Alpine).

## 4. Topology

```mermaid
flowchart LR
    MGMT["MGMT<br/>10.0.99.10<br/>2001:db8:0:99::10"] -- "eth0 — Gi0/1<br/>10.0.99.0/24" --- R1
    USER["USER<br/>10.0.10.10<br/>2001:db8:0:10::10"] -- "eth0 — Gi0/2<br/>10.0.10.0/24<br/>USER-V6-IN in" --- R1
    R1["R1<br/>Lo0 10.0.0.1 / 2001:db8::1"] -- "Gi0/0 10.255.12.0/30 Gi0/0" --- R2["R2<br/>Lo0 10.1.0.1"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Description |
|---|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | 2001:db8::1/128 | Management address |
| R1 | Gi0/0 | 10.255.12.1/30 | 2001:db8:ffff:12::1/64 | To R2 |
| R1 | Gi0/1 | 10.0.99.1/24 | 2001:db8:0:99::1/64 | Management segment |
| R1 | Gi0/2 | 10.0.10.1/24 | 2001:db8:0:10::1/64 | User LAN, IPv6 filter inbound |
| R2 | Lo0 / Gi0/0 | 10.1.0.1/32 / 10.255.12.2/30 | 2001:db8:1::1/128 / 2001:db8:ffff:12::2/64 | |
| MGMT | eth0 | 10.0.99.10/24, gw 10.0.99.1 | 2001:db8:0:99::10/64, gw 2001:db8:0:99::1 | Static |
| USER | eth0 | 10.0.10.10/24, gw 10.0.10.1 | SLAAC from 2001:db8:0:10::/64 | |

## 6. VLAN Table

Not applicable — each segment is a routed router interface with one host; no switch or VLANs are used.

## 7. Configuration Files

| Device | Final |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |

MGMT and USER are configured with the Linux commands in section 8. Metadata: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Addressing.** Configure the interfaces, the static routes and `ipv6 unicast-routing` on R1 and R2
(see section 5). On MGMT: `sudo ip addr add 10.0.99.10/24 dev eth0`, `sudo ip route add default via 10.0.99.1`,
`sudo ip -6 addr add 2001:db8:0:99::10/64 dev eth0`, `sudo ip -6 route add default via 2001:db8:0:99::1`. Do the same
on USER for IPv4 (10.0.10.10/24) and let IPv6 autoconfigure. Ping R1 from both hosts.

**Task 2 — Console line.** Before touching the VTYs, make sure you cannot lock yourself out:

```text
R1(config)# username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
R1(config)# aaa new-model
R1(config)# aaa authentication login default local
R1(config)# aaa authorization exec default local
R1(config)# line con 0
R1(config-line)# exec-timeout 10 0
R1(config-line)# logging synchronous
R1(config)# no logging console
R1(config)# logging buffered 64000 informational
```

Log out and back in on the console with `netadmin`. With `aaa new-model`, line passwords and `login local` are
ignored: the `default` method list now applies to every line. `exec authorization` gives `netadmin` privilege 15
directly (`show privilege` → 15). Replace `CHANGE_ME_LAB_ONLY` with your own lab-only value; never store it in Git.

**Task 3 — SSH version 2.**

```text
R1(config)# ip domain name lab.example.com
R1(config)# crypto key generate rsa modulus 2048 label R1-SSH
R1(config)# ip ssh rsa keypair-name R1-SSH
R1(config)# ip ssh version 2
R1(config)# ip ssh time-out 60
R1(config)# ip ssh authentication-retries 3
R1(config)# login block-for 120 attempts 3 within 60
R1(config)# login on-failure log
R1(config)# login on-success log
```

**Task 4 — VTY lines.**

```text
R1(config)# ip access-list standard MGMT-V4
R1(config-std-nacl)# permit 10.0.99.0 0.0.0.255
R1(config-std-nacl)# deny any log
R1(config)# ipv6 access-list MGMT-V6
R1(config-ipv6-acl)# permit ipv6 2001:DB8:0:99::/64 any
R1(config-ipv6-acl)# deny ipv6 any any log
R1(config)# line vty 0 4
R1(config-line)# access-class MGMT-V4 in
R1(config-line)# ipv6 access-class MGMT-V6 in
R1(config-line)# exec-timeout 10 0
R1(config-line)# transport input ssh
R1(config)# line vty 5 15
R1(config-line)# transport input none
```

Test from MGMT: `ssh netadmin@10.0.99.1` and `ssh netadmin@2001:db8:0:99::1` succeed. Older IOS releases offer only
`ssh-rsa` host keys and `diffie-hellman-group14-sha1`; if OpenSSH refuses them, add
`-o HostKeyAlgorithms=+ssh-rsa -o KexAlgorithms=+diffie-hellman-group14-sha1` for this lab. Negative tests:
`telnet 10.0.99.1` from MGMT is refused (transport), `ssh netadmin@10.0.10.1` from USER is refused (access class),
and `ssh -l netadmin 10.0.0.1` from R2 is refused. Watch the `%SEC-6-IPACCESSLOGNP` / `SSH` messages in
`show logging`.

**Task 5 — HTTPS instead of HTTP.**

```text
R1(config)# no ip http server
R1(config)# ip http secure-server
R1(config)# ip http authentication local
R1(config)# ip http access-class ipv4 MGMT-V4
```

From MGMT: `curl -k -u netadmin https://10.0.99.1/level/15/exec/-/show/clock/CR` returns the clock (curl prompts
for the password; `-k` accepts the router's self-signed certificate in this lab). `curl http://10.0.99.1/` must
fail (connection refused), and the same HTTPS request from USER must fail. On some releases the access-class
command takes a number (`ip http access-class 99`); use a numbered standard ACL there.

**Task 6 — SCP (router as server).**

```text
R1(config)# ip scp server enable
```

From MGMT (`-O` forces the classic SCP protocol, because IOS has no SFTP server):

```bash
scp -O netadmin@10.0.99.1:system:running-config ./R1-running.cfg
scp -O ./banner.txt netadmin@10.0.99.1:flash:/banner.txt
```

SCP needs `aaa authorization exec` with a privilege-15 result; that is why Task 2 configured it.

**Task 7 — TFTP (router as client).** On MGMT set `TFTP_OPTIONS="--secure --create"` in `/etc/default/tftpd-hpa`,
`sudo chown tftp:tftp /srv/tftp` and `sudo systemctl restart tftpd-hpa`. On R1:

```text
R1(config)# ip tftp source-interface GigabitEthernet0/1
R1# copy running-config tftp://10.0.99.10/R1-confg
R1# copy tftp://10.0.99.10/R1-confg flash:R1-restore.cfg
```

Without `--create`, tftpd-hpa refuses to write a file that does not exist yet; without the source interface, R1
could send from an address the server's firewall does not expect.

**Task 8 — FTP (router as client).** On MGMT create a local user `labftp` (`sudo adduser labftp`, choose a lab-only
password) and set `write_enable=YES` in `/etc/vsftpd.conf`, then restart vsftpd. On R1:

```text
R1(config)# ip ftp source-interface GigabitEthernet0/1
R1(config)# ip ftp username labftp
R1(config)# ip ftp password CHANGE_ME_LAB_ONLY
R1# copy running-config ftp://10.0.99.10/R1-ftp.cfg
```

Put the password you chose on MGMT in place of the placeholder. Unlike TFTP, FTP authenticates the user — but both
the password and the configuration travel in clear text, so SCP is preferred for anything sensitive.

**Task 9 — Automatic archive.**

```text
R1(config)# archive
R1(config-archive)# path tftp://10.0.99.10/$h-$t
R1(config-archive)# write-memory
R1# write memory
R1# show archive
```

Every `write memory` now writes a copy named after the hostname and a timestamp to the TFTP server.

**Task 10 — IPv6 traffic filter on the user LAN.**

```text
R1(config)# ipv6 access-list USER-V6-IN
R1(config-ipv6-acl)# permit icmp any any nd-ns
R1(config-ipv6-acl)# permit icmp any any nd-na
R1(config-ipv6-acl)# permit icmp any any router-solicitation
R1(config-ipv6-acl)# deny tcp 2001:DB8:0:10::/64 any eq 22 log
R1(config-ipv6-acl)# deny tcp 2001:DB8:0:10::/64 any eq 443 log
R1(config-ipv6-acl)# deny ipv6 2001:DB8:0:10::/64 2001:DB8:0:99::/64 log
R1(config-ipv6-acl)# permit ipv6 2001:DB8:0:10::/64 any
R1(config-ipv6-acl)# deny ipv6 any any log
R1(config)# interface GigabitEthernet0/2
R1(config-if)# ipv6 traffic-filter USER-V6-IN in
```

The three ICMP lines come first because the final explicit `deny ipv6 any any` overrides the implicit ND permits
that IOS appends to every IPv6 ACL. Tests from USER: `ping -6 2001:db8:1::1` (R2) works; `ping -6 2001:db8:0:99::10`
fails; `curl -k https://[2001:db8::1]/` and `ssh netadmin@2001:db8::1` fail. Then remove the three ICMP lines
temporarily, run `clear ipv6 neighbors` on R1 and watch IPv6 from USER stop entirely after the neighbor entry
expires — put them back.

## 9. Verification

| Command | Device | Expected result / what it proves |
|---|---|---|
| `show line` / `show running-config \| section line` | R1 | con 0 timeout 10 min; vty 0 4 SSH only with both access classes; vty 5 15 `transport input none` |
| `show ip ssh` | R1 | `SSH Enabled - version 2.0`, retries 3, timeout 60 |
| `show crypto key mypubkey rsa R1-SSH` | R1 | 2048-bit key |
| `show ssh` | R1 | Session from 10.0.99.10, version 2.0, encryption aes |
| `show users` | R1 | netadmin on vty from 10.0.99.10 |
| `show login` | R1 | Block-for 120 s after 3 failures in 60 s |
| `show ip http server secure status` | R1 | `HTTP secure server status: Enabled`, access class MGMT-V4 |
| `show ip http server status \| include server status` | R1 | `HTTP server status: Disabled` |
| `show access-lists MGMT-V4` / `show ipv6 access-list MGMT-V6` | R1 | Deny counters increase after the R2/USER negative tests |
| `show archive` | R1 | Archive entries on tftp://10.0.99.10/ |
| `show ipv6 access-list USER-V6-IN` | R1 | ND lines matching; deny-22/443/mgmt lines counting after USER tests |
| `ls -l /srv/tftp ~labftp` | MGMT | R1-confg, R1-*-archive files and R1-ftp.cfg |

## 10. Expected Output

Representative output.

```text
R1# show ip ssh
SSH Enabled - version 2.0
Authentication methods:publickey,keyboard-interactive,password
Authentication timeout: 60 secs; Authentication retries: 3
Minimum expected Diffie Hellman key size : 2048 bits
IOS Keys in SECSH format(ssh-rsa, base64 encoded): R1-SSH
```

```text
R1# show ipv6 access-list USER-V6-IN
IPv6 access list USER-V6-IN
    permit icmp any any nd-ns (12 matches) sequence 10
    permit icmp any any nd-na (9 matches) sequence 20
    permit icmp any any router-solicitation (2 matches) sequence 30
    deny tcp 2001:DB8:0:10::/64 any eq 22 log (3 matches) sequence 40
    deny tcp 2001:DB8:0:10::/64 any eq 443 log (2 matches) sequence 50
    deny ipv6 2001:DB8:0:10::/64 2001:DB8:0:99::/64 log (5 matches) sequence 60
    permit ipv6 2001:DB8:0:10::/64 any (8 matches) sequence 70
    deny ipv6 any any log sequence 80
```

```text
R1# copy running-config tftp://10.0.99.10/R1-confg
Address or name of remote host [10.0.99.10]?
Destination filename [R1-confg]?
!!
3417 bytes copied in 1.104 secs (3095 bytes/sec)
```

```text
R1# show archive
The maximum archive configurations allowed is 10.
The next archive file will be named tftp://10.0.99.10/R1-Dec-23-10-14-22.071-1
 Archive #  Name
   1        tftp://10.0.99.10/R1-Dec-23-10-12-05.339-0 <- Most Recent
```

```text
mgmt$ curl -k -u netadmin https://10.0.99.1/level/15/exec/-/show/clock/CR
Enter host password for user 'netadmin':
<HTML><HEAD><TITLE>R1 Home Page</TITLE></HEAD>
...
*10:15:31.507 UTC Wed Dec 23 2026
```

## 11. Troubleshooting Scenarios

Introduce each fault on the finished lab, observe it, then revert.

| # | Break it | Symptom | Diagnose with | Root cause / fix |
|---|---|---|---|---|
| A | `line vty 0 4` → `transport input telnet` | SSH from MGMT: `Connection refused` | `show line vty 0 \| include Allowed`, `show running-config \| section vty` | Transport does not include SSH → `transport input ssh` |
| B | `no aaa authorization exec default local` | SSH works but SCP fails with `Privilege denied`; users land at privilege 1 | `show privilege` after login; `debug ip scp` | SCP needs exec authorization returning level 15 → restore the method list |
| C | On MGMT remove `--create` from TFTP_OPTIONS | `copy running-config tftp:` → `%Error opening tftp://10.0.99.10/R1-new (Permission denied)` / `(File not found)` | `sudo journalctl -u tftpd-hpa`, `tcpdump -ni eth0 udp port 69` on MGMT | Server cannot create new files → re-add `--create` |
| D | `ip tftp source-interface GigabitEthernet0/0` and add a rule on MGMT that only accepts 10.0.99.0/24 (`sudo ufw allow from 10.0.99.0/24 to any port 69 proto udp`, then `sudo ufw enable`) | TFTP times out | `tcpdump` on MGMT shows packets from 10.255.12.1 | Wrong source → restore Gi0/1 (and remove the ufw rules afterwards) |
| E | `ipv6 access-list USER-V6-IN` without the `nd-na`/`nd-ns` lines | USER loses all IPv6 after a few minutes | `show ipv6 neighbors Gi0/2` (INCMP), deny counters | Explicit final deny overrides implicit ND permits → permit ND first |
| F | `ipv6 access-class MGMT-V6 in` removed | IPv6 SSH from R2 (`ssh -l netadmin 2001:DB8:FFFF:12::1`) reaches the login prompt; USER is still blocked, but only by the Gi0/2 traffic filter | `show ipv6 access-list MGMT-V6` counters stay at 0 | IPv4 access class does not filter IPv6 → configure both |

## 12. Final Solution

R1 uses local AAA (`default` login and exec lists) on every line, a 10-minute console timeout, SSH v2 only on
vty 0–4 with IPv4 and IPv6 access classes and brute-force protection, vty 5–15 disabled, HTTPS only with local
authentication and an access class, SCP server, TFTP/FTP clients sourced from the management interface, automatic
archive to TFTP, and an IPv6 traffic filter on the user LAN that preserves neighbor discovery. Final configs:
[R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg).

## 13. Lessons Learned

- Secure the console first; `aaa new-model` changes how every line authenticates.
- Filter VTY access for IPv4 **and** IPv6 (`access-class` and `ipv6 access-class`).
- `transport input ssh` plus disabled spare VTYs closes Telnet; `no ip http server` closes cleartext HTTP.
- SCP depends on exec authorization; TFTP has no authentication; FTP authenticates but sends cleartext.
- Set source interfaces for TFTP/FTP so servers and firewalls see a predictable address.
- Any IPv6 ACL that ends with an explicit deny must permit NS/NA (and RS/RA where needed) first.

> **ملاحظة:** فلترة خطوط VTY لعناوين IPv4 لا تحمي IPv6؛ استخدم `ipv6 access-class` أيضاً.

## 14. Cleanup and Reset

On MGMT delete the transferred files (`sudo rm /srv/tftp/R1-*` and the files in the labftp home), remove the lab
user (`sudo deluser --remove-home labftp`) and any ufw rules you added (`sudo ufw disable`). On R1 delete test files
from flash (`delete flash:R1-restore.cfg`, `delete flash:banner.txt`) and the RSA key if you want to repeat Task 3
(`crypto key zeroize rsa R1-SSH`). Then `write erase` + `reload` R1 and R2, or stop, wipe and delete the CML lab
(GNS3/EVE-NG: delete the project).
