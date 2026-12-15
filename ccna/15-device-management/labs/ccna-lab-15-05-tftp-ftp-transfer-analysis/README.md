# Lab 15-05 — TFTP, FTP and SCP Compared: Captures, Throughput, Integrity and Filter Faults

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-15-05-tftp-ftp-transfer-analysis` |
| Track / Module | CCNA — [15 Device Management](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML (3 nodes: fits CML-Free); not Packet Tracer |
| Requirements | 2 x Cisco IOSv 15.9 (CML licence or own images; CML-Free uses IOL); free Ubuntu with tftpd-hpa, vsftpd and OpenSSH; Wireshark — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 4.9 |
| Validation status | Static review — not executed on an emulator; all output is representative |

## 1. Objective

- Transfer configurations and files between IOS and a server with TFTP, FTP and SCP, and document from captures which transport, ports, authentication and confidentiality each one uses.
- Explain why TFTP and FTP are hard to filter by port number (TFTP moves the transfer to new UDP ports; FTP opens a separate data connection) and fix a filter that permits only ports 69 and 21.
- Control the source address of IOS file transfers so that server-side and path filters can be written precisely.
- Measure how TFTP's one-block-at-a-time design and its block size limit throughput when delay is added, and compare with FTP.
- Verify file integrity with MD5 on both ends and calculate the classic TFTP file-size limit.

## 2. Scenario

A branch router must back up its configuration nightly and occasionally download a new image from a file server in
the data center. Security placed a filter on R2 that "permits TFTP, FTP and SSH from the branch router". Since then:
backups fail, the image download "starts and then stops", and when it works a 1 MB file takes far longer than the
link should allow. The security team also wants to know which of the three protocols exposes passwords on the wire.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Branch router, file-transfer client | Cisco IOSv 15.9 | not suitable | 1 |
| R2 | Filtering router (`FILE-SERVICES` inbound on Gi0/1) | Cisco IOSv 15.9 | not suitable | 1 |
| SRV1 | TFTP, FTP and SCP server | Ubuntu 22.04 container or VM | not suitable | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 x2 — licensed Cisco images included with CML; CML-Free substitutes IOL. 3 nodes fit CML-Free.
- SRV1 (free): `sudo apt install tftpd-hpa vsftpd openssh-server iproute2 tcpdump`. `tc netem` needs NET_ADMIN; use a VM node if the container refuses it.
- Wireshark (free) on the emulator host.
- Packet Tracer has TFTP/FTP server services, but you cannot see ephemeral ports, block-size negotiation or the ACL interaction at this depth.

## 4. Topology

```mermaid
flowchart LR
    R1["R1<br/>Lo0 10.1.0.1 (transfer source)<br/>TFTP / FTP / SCP client"] -- "Gi0/1 .1 — .2 Gi0/1<br/>10.255.12.0/30<br/>ACL FILE-SERVICES in" --- R2["R2"]
    R2 -- "Gi0/0 .1 — eth0<br/>10.0.99.0/24" --- SRV1["SRV1 10.0.99.100<br/>tftpd-hpa UDP 69 (data 50000–50100)<br/>vsftpd TCP 21 (passive 40000–40100)<br/>OpenSSH TCP 22"]
```

Capture points: **C1** R1–R2, **C2** R2–SRV1.

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Description |
|---|---|---|---|
| R1 | Lo0 | 10.1.0.1/32 | Source of all file transfers (final state) |
| R1 | Gi0/1 | 10.255.12.1/30 | WAN |
| R2 | Gi0/1 | 10.255.12.2/30 | WAN, `FILE-SERVICES` inbound |
| R2 | Gi0/0 | 10.0.99.1/24 | Server LAN gateway |
| SRV1 | eth0 | 10.0.99.100/24 (gw 10.0.99.1) | File server |

## 6. VLAN Table

Not applicable — all links are routed point-to-point or single-host segments; this lab has no Layer 2 segmentation.

## 7. Configuration Files

| Device | Initial (with faults) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |

SRV1 is configured with the commands in Task 1. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build the file server**

```bash
sudo ip addr add 10.0.99.100/24 dev eth0 && sudo ip route add default via 10.0.99.1
# TFTP: allow uploads and pin the transfer ports to a known range
sudo sed -i 's|^TFTP_OPTIONS=.*|TFTP_OPTIONS="--secure --create --port-range 50000:50100"|' /etc/default/tftpd-hpa
sudo chown tftp:tftp /srv/tftp && sudo systemctl restart tftpd-hpa
# FTP: local user with write access, passive ports pinned to a range
sudo adduser --disabled-password --gecos "" backup && sudo passwd backup      # type a lab-only password
printf 'write_enable=YES\npasv_enable=YES\npasv_min_port=40000\npasv_max_port=40100\n' | sudo tee -a /etc/vsftpd.conf
sudo systemctl restart vsftpd
# Test files
sudo dd if=/dev/urandom of=/srv/tftp/test-1m.bin bs=1M count=1
sudo cp /srv/tftp/test-1m.bin /home/backup/ && sudo chown backup: /home/backup/test-1m.bin
md5sum /srv/tftp/test-1m.bin
```

Load the **initial** configs on R1 and R2. Set R1's FTP password to the one you chose
(`ip ftp password <secret>`; the committed config shows `CHANGE_ME_LAB_ONLY`).

**Task 2 — First attempt, and the source-address fault**

```text
R1# copy running-config tftp://10.0.99.100/R1-confg
R1# copy running-config ftp://10.0.99.100/R1-confg
```

Both fail (timeout / `%Error opening`). On R2:

```text
R2# show access-lists FILE-SERVICES
R2# show logging | include FILE-SERVICES
```

Line 90 logs packets from **10.255.12.1**: without a source-interface setting, IOS sources the transfer from the
outgoing interface, but the filter (and in production the server's own allow-list) expects 10.1.0.1. Fix on R1:

```text
R1(config)# ip tftp source-interface Loopback0
R1(config)# ip ftp source-interface Loopback0
R1(config)# ip ssh source-interface Loopback0
```

**Task 3 — TFTP: the transfer moves to new ports**

Capture on C2 with the filter `tftp || udp portrange 50000-50100`, then:

```text
R1# copy running-config tftp://10.0.99.100/R1-confg
```

Still failing, but now line 10 of the ACL matches once. In the capture, the Write Request goes to UDP 69, and the
server answers from a **new** port in 50000–50100; every following packet from R1 goes to that new port, which the
filter does not permit. That is how TFTP works (RFC 1350): port 69 is only for the first request. Fix R2:

```text
R2(config)# ip access-list extended FILE-SERVICES
R2(config-ext-nacl)# 15 permit udp host 10.1.0.1 gt 1023 host 10.0.99.100 range 50000 50100
```

Repeat the copy, then document from the capture: the opcodes (WRQ, DATA, ACK), the 512-byte default block, one ACK
per block, no user name or password anywhere, and the configuration readable in clear text.

**Task 4 — FTP: control and data connections**

Capture on C2 with `ftp || ftp-data || tcp portrange 40000-40100`, then:

```text
R1# copy running-config ftp://10.0.99.100/R1-confg
```

The TCP session to port 21 succeeds — the capture shows `USER backup` and `PASS <your password>` **in clear text** —
then the transfer stalls. The `227 Entering Passive Mode (10,0,99,100,156,x)` reply tells R1 to open a second TCP
connection to port 156 × 256 + x (in 40000–40100), and the filter drops it. Compute the port from the reply, then fix:

```text
R2(config-ext-nacl)# 25 permit tcp host 10.1.0.1 host 10.0.99.100 range 40000 40100
```

As a comparison, try active mode once (`R1(config)# no ip ftp passive`): the server now opens the data connection
from its port 20 **toward** R1. It passes R2 because `FILE-SERVICES` only filters traffic from the branch — but a
firewall in front of the branch would block it, which is why passive mode is the usual choice. Restore
`ip ftp passive`.

**Task 5 — Throughput over delay: TFTP lock-step versus FTP**

Add 10 ms of delay on SRV1 and download the same 1 MB file with each protocol to the router's `null:` device
(nothing is written to flash):

```bash
sudo tc qdisc add dev eth0 root netem delay 10ms
```

```text
R1# copy tftp://10.0.99.100/test-1m.bin null:
R1(config)# ip tftp blocksize 8192
R1# copy tftp://10.0.99.100/test-1m.bin null:
R1# copy ftp://10.0.99.100/test-1m.bin null:
R1# copy scp://backup@10.0.99.100/test-1m.bin null:
```

IOS prints `bytes copied in N secs`. Predict the TFTP times first: each block needs one round trip, so throughput
≈ block size / RTT.

```text
512 B / 0.011 s ≈ 46.5 kB/s  → 1,048,576 B ≈ 22.5 s
8192 B / 0.011 s ≈ 745 kB/s → 1,048,576 B ≈ 1.4 s
```

Record measured versus predicted, and explain why FTP and SCP are far less sensitive to delay (TCP keeps many
segments in flight). If the 8192 block size has no effect, check in the capture whether the server acknowledged
the `blksize` option (OACK packet). Remove the delay: `sudo tc qdisc del dev eth0 root`.

**Task 6 — Integrity and the size limit**

Copy the test file to flash and compare hashes:

```text
R1# copy tftp://10.0.99.100/test-1m.bin flash:test-1m.bin
R1# verify /md5 flash:test-1m.bin
```

The MD5 must equal `md5sum` on SRV1. Then calculate the TFTP size limit for a client and server that do not
support block-number roll-over: the block number is 16 bits, so the maximum is 65,535 blocks. Answer for 512-byte
and 8192-byte blocks and state which protocol you would choose for a 600 MB IOS XE image and why. Delete the test
file: `delete flash:test-1m.bin`.

**Task 7 — Deliverable: protocol comparison**

| Property | TFTP | FTP | SCP |
|---|---|---|---|
| Transport and ports | ? | ? | ? |
| Authentication | ? | ? | ? |
| Confidentiality on the wire | ? | ? | ? |
| Firewall friendliness | ? | ? | ? |
| Throughput over delay (your Task 5 numbers) | ? | ? | ? |
| Typical use on network devices | ? | ? | ? |

Each cell must cite a capture or a measurement from this lab.

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `show access-lists FILE-SERVICES` | R2 | Lines 10/15 (TFTP), 20/25 (FTP) and 30 (SSH) match; line 90 stops increasing |
| `copy running-config tftp://10.0.99.100/R1-confg` | R1 | TFTP backup succeeds from source 10.1.0.1 |
| `copy running-config ftp://10.0.99.100/R1-confg` | R1 | FTP passive backup succeeds |
| `copy tftp://... null:` with block size 512 / 8192 | R1 | Measured TFTP throughput matches the block-size / RTT prediction |
| `verify /md5 flash:test-1m.bin` vs `md5sum` | R1, SRV1 | The file arrived intact |
| `show running-config \| include ip (tftp\|ftp\|ssh) source` | R1 | All clients use Loopback0 |
| Captures on C2 | Wireshark | TFTP port change, FTP clear-text credentials and PASV port, SCP encrypted |

## 10. Expected Output

Representative output (times depend on your host).

Before Task 2:

```text
%SEC-6-IPACCESSLOGP: list FILE-SERVICES denied udp 10.255.12.1(55821) -> 10.0.99.100(69), 1 packet
```

After all fixes:

```text
R2# show access-lists FILE-SERVICES
Extended IP access list FILE-SERVICES
    10 permit udp host 10.1.0.1 host 10.0.99.100 eq tftp (4 matches)
    15 permit udp host 10.1.0.1 gt 1023 host 10.0.99.100 range 50000 50100 (2310 matches)
    20 permit tcp host 10.1.0.1 host 10.0.99.100 eq ftp (61 matches)
    25 permit tcp host 10.1.0.1 host 10.0.99.100 range 40000 40100 (412 matches)
    30 permit tcp host 10.1.0.1 host 10.0.99.100 eq 22 (380 matches)
    40 permit icmp any any
    90 deny ip any any log (7 matches)
```

```text
R1# copy tftp://10.0.99.100/test-1m.bin null:
Accessing tftp://10.0.99.100/test-1m.bin...
Loading test-1m.bin from 10.0.99.100 (via GigabitEthernet0/1): !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
[OK - 1048576 bytes]

1048576 bytes copied in 23.112 secs (45369 bytes/sec)
```

```text
R1# verify /md5 flash:test-1m.bin
............................................Done!
verify /md5 (flash:test-1m.bin) = 6f1ed002ab5595859014ebf0951522d9
```

Capture of the FTP control connection (clear text):

```text
USER backup
331 Please specify the password.
PASS <shown in clear text>
230 Login successful.
PASV
227 Entering Passive Mode (10,0,99,100,156,90).      -> data port 156*256+90 = 40026
STOR R1-confg
```

Size-limit answer: 65,535 × 512 = 33,553,920 bytes (about 32 MB); 65,535 × 8,192 = 536,862,720 bytes (about 512 MB).

## 11. Troubleshooting Scenarios

**Fault A — Wrong source address (planted)**

- *Break it:* initial R1 config (no `source-interface` commands).
- *Symptoms:* every TFTP/FTP/SCP copy times out; ping from R1 to SRV1 works.
- *Diagnose:* `show logging | include FILE-SERVICES` on R2 names source 10.255.12.1.
- *Root cause:* IOS sources the transfer from the exit interface; the filter trusts only the loopback.
- *Fix:* `ip tftp|ftp|ssh source-interface Loopback0`.

**Fault B — TFTP filtered by port 69 only (planted)**

- *Break it:* initial R2 config (no line 15).
- *Symptoms:* the copy starts (`Accessing tftp://...`) and then times out; line 10 counts one packet per attempt.
- *Diagnose:* capture: the server replies from a port in 50000–50100; R2 drops R1's acknowledgements to that port.
- *Root cause:* TFTP uses port 69 only for the initial request.
- *Fix:* permit the server's transfer port range (pinned with `--port-range`), or use a stateful firewall with a TFTP inspection.

**Fault C — FTP filtered by port 21 only (planted)**

- *Break it:* initial R2 config (no line 25).
- *Symptoms:* login succeeds, transfer hangs; vsftpd logs the login but no file.
- *Diagnose:* capture: `227 Entering Passive Mode (...)` followed by SYNs from R1 to 40000–40100 that never reach SRV1.
- *Root cause:* FTP data travels in a separate TCP connection on a negotiated port.
- *Fix:* permit the pinned passive range (line 25).

**Fault D — Upload refused by the server**

- *Break it:* on SRV1 remove `--create` from `TFTP_OPTIONS` and restart tftpd-hpa.
- *Symptoms:* `copy running-config tftp://...` fails with an error from the server, while downloads still work.
- *Diagnose:* the capture shows an ERROR packet (opcode 5) instead of an ACK to the WRQ; `journalctl -u tftpd-hpa`.
- *Root cause:* tftpd-hpa only overwrites existing files unless `--create` is set.
- *Fix:* restore `--create` (and make sure `/srv/tftp` is owned by `tftp`).

## 12. Final Solution

R1 sources TFTP, FTP and SSH/SCP transfers from Loopback0, uses passive FTP and a TFTP block size of 8192 bytes. R2
permits the TFTP request port and the server's pinned TFTP transfer range, the FTP control port and the pinned
passive range, and SSH — all only from 10.1.0.1 to 10.0.99.100. Configs: [R1](configs/final/R1.cfg) ·
[R2](configs/final/R2.cfg).

## 13. Lessons Learned

- TFTP is UDP, unauthenticated and clear text, with one block in flight: simple and supported by every boot loader (ROMMON, PXE), but slow over delay and limited in file size without block-size or roll-over support.
- FTP is TCP with a login, but credentials and data cross the network in clear text, and it needs a second connection whose port is negotiated at run time.
- SCP (over SSH) authenticates and encrypts, and uses one well-known port — the right default for configurations and images.
- Port-based filters must account for ephemeral transfer ports; pin the server's port ranges or use protocol-aware inspection.
- Always set the source interface of management traffic and verify transferred images with a hash.

> **ملاحظة:** بروتوكول TFTP يستخدم المنفذ 69 للطلب الأول فقط ثم ينتقل النقل إلى منافذ جديدة، وFTP يرسل كلمة المرور بنص واضح، أما SCP فيشفّر كل شيء.

### References

- RFC 1350 — The TFTP Protocol (Revision 2): <https://www.rfc-editor.org/rfc/rfc1350>
- RFC 2348 — TFTP Blocksize Option: <https://www.rfc-editor.org/rfc/rfc2348>
- RFC 959 — File Transfer Protocol: <https://www.rfc-editor.org/rfc/rfc959>
- Cisco — Using the Cisco IOS File System / copy command reference: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/fundamentals/command/cf_command_ref.html>

## 14. Cleanup and Reset

1. **SRV1:** `sudo tc qdisc del dev eth0 root` (if still set); delete `/srv/tftp/R1-confg`, `/srv/tftp/test-1m.bin`
   and the files in `/home/backup`; remove the lab lines from `/etc/vsftpd.conf`, restore the original
   `TFTP_OPTIONS`, restart both services, and remove the user with `sudo deluser --remove-home backup`. The copied
   configurations contain device secrets — do not keep them.
2. **R1:** `delete flash:test-1m.bin` if it is still there.
3. **Reset the routers:** `write erase` and `reload` (answer `no` to *Save?*), then paste [configs/initial](configs/initial/).
4. **Emulator project.** GNS3: delete the project or rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs --configs initial`.
   CML: stop, wipe and delete the lab.
