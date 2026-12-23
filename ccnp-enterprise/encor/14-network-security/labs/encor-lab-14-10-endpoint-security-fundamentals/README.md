# Lab 14-10 — Endpoint Security Fundamentals: Host Firewall, Anti-Malware, Custom Detections, Telemetry and Posture

**Scope:** Exam — ENCOR 350-401 v1.2

| Item | Value |
|---|---|
| Lab ID | `encor-lab-14-10-endpoint-security-fundamentals` |
| Track / Module | CCNP ENCOR — [14 Network Security](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | CML, EVE-NG, GNS3 |
| Requirements | IOSvL2 15.2 (CML reference image; IOL-L2 on CML-Free), 3 × Ubuntu with nftables/ClamAV/auditd/nmap/rsyslog (free). 4 nodes — fits CML-Free. No commercial EDR needed |
| Exam mapping | ENCOR 350-401 v1.2 — 5.4.b Endpoint security |
| Validation status | Static review — switch config checked by `tools/lint_configs.py`; `posture_check.py` lint-checked; not executed in an emulator |

## 1. Objective

- Name the functions of an enterprise endpoint security product and map each one to a concrete control on a Linux host.
- Enforce a default-deny host firewall and prove it from another endpoint with a port scan.
- Detect and quarantine a file with anti-malware signatures, including a hash-based custom detection you create.
- Collect execution telemetry with auditd and forward it to a central collector, then find the event there.
- Evaluate endpoint posture with a script that produces a machine-readable compliance verdict.
- Protect endpoints from each other at the access switch (port security, DHCP snooping, dynamic ARP inspection).

## 2. Scenario

The company is selecting an endpoint protection platform (EPP/EDR such as Cisco Secure Endpoint). Before the
pilot, the security team wants every engineer to understand what such an agent actually does on a host and how
the network supports it. You build the same functions with open-source tools on a Linux workstation, attack and
test them, and produce a posture report that a NAC system could consume in Lab 14-12.

| Endpoint security function | Commercial example (concept) | This lab |
|---|---|---|
| Host firewall | Agent-managed firewall policy | nftables default-deny input |
| Signature anti-malware | File reputation / AV engine | ClamAV + freshclam |
| Custom detections | Simple custom detection list (SHA-256) | ClamAV `.hsb` hash signature |
| Quarantine | Agent quarantine | `clamscan --move` |
| Behaviour telemetry (EDR) | Device trajectory, process events | auditd execve/exec watch → syslog |
| Central visibility | Cloud console | rsyslog collector SRV-LOG |
| Posture / compliance | NAC posture agent | `posture_check.py` JSON |
| Neighbour protection | Switch security features | port security, DHCP snooping, DAI |

## 3. Required Devices

| Device | Role | Suggested image | Qty |
|---|---|---|---|
| SW1 | Access switch, gateway, DHCP server | IOSvL2 15.2 (CML reference); CML-Free: IOL-L2 | 1 |
| PC1 | Managed endpoint | Ubuntu 22.04/24.04 with `nftables`, `clamav`, `clamav-daemon`, `auditd`, `audispd-plugins` (22.04) or `audisp` plugins (24.04), `python3` (free) | 1 |
| PC2 | Unmanaged endpoint / attacker | Ubuntu 22.04/24.04 with `nmap` (free) | 1 |
| SRV-LOG | Central log collector | Ubuntu 22.04/24.04 with `rsyslog` (free) | 1 |

`freshclam` needs Internet access to download signatures. Without it, Tasks 4–5 still work with the custom
hash signature only; note this in your posture result (signatures missing).

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1 managed endpoint<br/>DHCP 10.0.10.50+<br/>nftables, ClamAV, auditd"] -- "Gi0/0 VLAN 10<br/>port-security, DHCP snooping, DAI" --- SW1["SW1 (IOSvL2)<br/>Vlan10 10.0.10.1<br/>Vlan100 10.0.100.1"]
    PC2["PC2 unmanaged / attacker<br/>DHCP"] -- "Gi0/1 VLAN 10" --- SW1
    SW1 -- "Gi0/2 VLAN 100" --- LOG["SRV-LOG 10.0.100.20<br/>rsyslog TCP/UDP 514"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Notes |
|---|---|---|---|
| SW1 | Vlan10 | 10.0.10.1/24 | DHCP pool USERS (.50–.254) |
| SW1 | Vlan100 | 10.0.100.1/24 | Syslog source |
| PC1 | eth0 | DHCP (e.g. 10.0.10.50) | Managed endpoint |
| PC2 | eth0 | DHCP (e.g. 10.0.10.51) | Attacker |
| SRV-LOG | eth0 | 10.0.100.20/24, gw 10.0.100.1 | Collector |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | Gi0/0, Gi0/1 |
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 | Gi0/2 |
| 666 | BLACKHOLE | — | — | Gi0/3, Gi1/0–3 (shutdown) |

## 7. Configuration Files

| Item | File |
|---|---|
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| Posture script | [scripts/posture_check.py](scripts/posture_check.py) |

## 8. Implementation Steps

**Task 1 — Access edge.** Apply SW1.cfg. Let PC1 and PC2 obtain addresses (`sudo dhclient -v eth0`). Verify
`show ip dhcp snooping binding` lists both, and `show port-security interface Gi0/0` shows a sticky MAC.

**Task 2 — Baseline exposure.** On PC1 install the tools:

```bash
sudo apt-get install -y nftables clamav clamav-daemon auditd audispd-plugins python3   # 24.04: auditd + audispd-plugins also exist
sudo apt-get install -y openssh-server && sudo systemctl enable --now ssh               # a service to expose on purpose
```

From PC2 record what is reachable: `sudo nmap -sS -p- --min-rate 2000 <PC1-IP>` and `ping -c3 <PC1-IP>`.

**Task 3 — Default-deny host firewall.** On PC1:

```bash
sudo nft flush ruleset
sudo nft add table inet filter
sudo nft 'add chain inet filter input { type filter hook input priority 0; policy drop; }'
sudo nft add rule inet filter input ct state established,related accept
sudo nft add rule inet filter input iif lo accept
sudo nft add rule inet filter input ip protocol icmp icmp type echo-request limit rate 5/second accept
sudo nft add rule inet filter input ip saddr 10.0.100.0/24 tcp dport 22 accept
sudo nft add rule inet filter input counter log prefix '"nft-drop "' drop
sudo sh -c 'echo "#!/usr/sbin/nft -f" > /etc/nftables.conf; echo "flush ruleset" >> /etc/nftables.conf; nft list ruleset >> /etc/nftables.conf'
sudo systemctl enable nftables
```

Repeat the PC2 scan: TCP 22 is now *filtered*; only rate-limited ping answers. `sudo nft list chain inet filter input`
shows the drop counter; `journalctl -k | grep nft-drop` shows the scan attempts.

**Task 4 — Signatures, scan and quarantine.**

```bash
sudo systemctl stop clamav-freshclam && sudo freshclam && sudo systemctl start clamav-freshclam clamav-daemon
sudo mkdir -p /var/quarantine && sudo chmod 700 /var/quarantine
```

Optional: download the EICAR anti-malware test file from the EICAR website into `~/Downloads` and run
`clamscan --move=/var/quarantine ~/Downloads` — it is detected as `Eicar-Test-Signature` and moved.

**Task 5 — Custom hash detection (simple custom detection).** Create a harmless "malicious" script that the
signatures do not know, and block it by hash:

```bash
printf '#!/bin/sh\necho "simulated payload: $(id -un) $(hostname)"\n' > /tmp/invoice-update.sh
chmod +x /tmp/invoice-update.sh
clamscan /tmp/invoice-update.sh                      # OK - unknown to the signature set
sigtool --sha256 /tmp/invoice-update.sh | sed 's/:[^:]*$/:Lab.Custom.InvoiceUpdate/' > lab-custom.hsb
cat lab-custom.hsb                                   # <sha256>:<size>:Lab.Custom.InvoiceUpdate
clamscan -d lab-custom.hsb /tmp/invoice-update.sh    # FOUND
sudo cp lab-custom.hsb /var/lib/clamav/ && sudo systemctl restart clamav-daemon
clamdscan --fdpass /tmp/invoice-update.sh            # FOUND via the daemon too
```

Change one character in the script and scan again: it is no longer detected. Write down what this teaches about
hash-based detections versus behavioural detection.

**Task 6 — Execution telemetry to a collector.** On SRV-LOG enable reception (`/etc/rsyslog.conf`: uncomment
`module(load="imtcp")` and `input(type="imtcp" port="514")`, restart rsyslog; add `udp/514` too if you want the
switch logs). On PC1:

```bash
sudo auditctl -w /tmp -p x -k tmp_exec
sudo sed -i 's/^active = no/active = yes/' /etc/audit/plugins.d/syslog.conf   # 22.04 path
echo '*.* @@10.0.100.20:514' | sudo tee /etc/rsyslog.d/90-forward.conf
sudo systemctl restart auditd rsyslog
/tmp/invoice-update.sh
sudo ausearch -k tmp_exec -i | tail -n 20
```

Allow the forwarding through the host firewall (outbound is not filtered; return traffic is established). On SRV-LOG
`grep tmp_exec /var/log/syslog` shows the event with the executable path, user and PC1's host name.

**Task 7 — Posture assessment.** Copy `scripts/posture_check.py` to PC1 and run `sudo python3 posture_check.py`.
Read every check, fix the failures you can (e.g. set `PasswordAuthentication no` in `/etc/ssh/sshd_config` and
reload ssh, run updates), and run it again. Disk encryption cannot be fixed without reinstalling — record it as an
accepted exception. Save the final JSON; Lab 14-12 uses posture to decide network access.

**Task 8 — Protect endpoints from each other.** From PC2 try three neighbour attacks and record what SW1 does:

1. Rogue DHCP: `sudo apt-get install -y dnsmasq` then `sudo dnsmasq --no-daemon --port=0 --interface=eth0 --dhcp-range=10.0.10.200,10.0.10.210 --dhcp-option=3,10.0.10.66`; renew on PC1 → PC1 still receives the SW1 lease (`show ip dhcp snooping statistics` counts drops on untrusted Gi0/1).
2. ARP spoofing: `sudo arping -U -I eth0 -s 10.0.10.1 10.0.10.1` (gratuitous ARP claiming the gateway) → `show ip arp inspection statistics vlan 10` drops, log `%SW_DAI-4-DHCP_SNOOPING_DENY`.
3. MAC flood: `sudo macof -i eth0 -n 100` (package `dsniff`) → port-security violation counter increases, the port stays up (restrict mode).

## 9. Verification

| Command | Where | What it proves |
|---|---|---|
| `sudo nft list ruleset` | PC1 | Default-drop input, accept rules, counters |
| `nmap -sS` before/after | PC2 | Exposure reduced to the intended services |
| `clamscan -d lab-custom.hsb ...` / `clamdscan` | PC1 | Custom detection works on demand and in the daemon |
| `ls -l /var/quarantine` | PC1 | Detected file moved out of the user's reach |
| `sudo ausearch -k tmp_exec -i` | PC1 | Execution event recorded locally |
| `grep tmp_exec /var/log/syslog` | SRV-LOG | Telemetry centralised |
| `sudo python3 posture_check.py; echo $?` | PC1 | Compliance verdict and exit code |
| `show ip dhcp snooping binding` / `show ip arp inspection statistics` / `show port-security` | SW1 | Neighbour attacks blocked |

## 10. Expected Output

Representative output:

```text
$ clamscan -d lab-custom.hsb /tmp/invoice-update.sh
/tmp/invoice-update.sh: Lab.Custom.InvoiceUpdate.UNOFFICIAL FOUND

----------- SCAN SUMMARY -----------
Known viruses: 1
Scanned files: 1
Infected files: 1
```

```text
type=EXECVE msg=audit(12/15/2026 10:11:03.412:418) : argc=2 a0=/bin/sh a1=/tmp/invoice-update.sh
type=PATH msg=audit(12/15/2026 10:11:03.412:418) : item=0 name=/tmp/invoice-update.sh inode=262201 ...
type=SYSCALL msg=audit(12/15/2026 10:11:03.412:418) : arch=x86_64 syscall=execve success=yes exit=0 ... uid=student comm=invoice-update. exe=/usr/bin/dash key=tmp_exec
```

```text
{
  "host": "pc1",
  "checks": {
    "host_firewall": {"pass": true, "detail": "input policy drop"},
    "antimalware_signatures": {"pass": true, "detail": "newest signature file 2.3 h old (limit 48.0 h)"},
    "disk_encryption": {"pass": false, "detail": "root device chain part/disk has no crypt layer"},
    ...
  },
  "compliant": false
}
```

```text
SW1# show ip dhcp snooping statistics
 Packets Forwarded                                     = 42
 Packets Dropped                                       = 6
 Packets Dropped From untrusted ports                  = 6
```

## 11. Troubleshooting Scenarios

**Fault A — Host firewall blocks DHCP renewals?**

- *Break it:* nothing — investigate a common worry. Renew with `sudo dhclient -r eth0 && sudo dhclient eth0` while the drop policy is active.
- *Observation:* DHCP still works: the client uses a raw socket, so the netfilter input hook does not stop it; IPv4 replies to established flows are accepted.
- *Lesson:* test assumptions; but do add explicit rules for services such as IPv6 ND/RA if you enable IPv6 (ICMPv6 must be allowed).

**Fault B — Custom detection not triggered by the daemon**

- *Break it:* copy `lab-custom.hsb` to `/var/lib/clamav/` but do not restart or reload clamd.
- *Symptoms:* `clamscan -d` finds it, `clamdscan` reports OK.
- *Diagnose:* `clamdscan --version` / `sudo journalctl -u clamav-daemon` — signature count unchanged.
- *Fix:* `sudo systemctl restart clamav-daemon` (or `clamdtop`/`RELOAD`); in a commercial EPP, check that the policy containing the list was pushed to the endpoint group.

**Fault C — No telemetry on the collector**

- *Break it:* on SRV-LOG keep imtcp disabled.
- *Symptoms:* events appear in `ausearch` on PC1 but never on SRV-LOG.
- *Diagnose:* on PC1 `ss -tn dst 10.0.100.20` (no established 514 session) and `journalctl -u rsyslog` (connection refused); on SRV-LOG `ss -ltn | grep 514`.
- *Fix:* enable the TCP input; verify both ends.

**Fault D — PC1 loses network after a NIC swap**

- *Break it:* change PC1's MAC address (`sudo ip link set eth0 down; sudo ip link set eth0 address 52:54:00:aa:bb:cc; sudo ip link set eth0 up`).
- *Symptoms:* no DHCP lease; traffic silently dropped.
- *Diagnose:* `show port-security interface Gi0/0` — violation count rising, sticky MAC is the old one.
- *Fix:* `clear port-security sticky interface Gi0/0` after verifying the change is legitimate.

## 12. Final Solution

PC1 runs a persistent default-deny nftables policy, ClamAV with fresh signatures plus a SHA-256 custom detection
loaded into clamd, a quarantine directory, auditd execution monitoring of /tmp forwarded via rsyslog to SRV-LOG, and
a posture script with a JSON verdict. SW1 limits each user port to one learned MAC, trusts no DHCP server on access
ports and validates ARP against the snooping bindings. Files: [SW1](configs/final/SW1.cfg) · [posture_check.py](scripts/posture_check.py).

## 13. Lessons Learned

- Endpoint security is a stack: prevention (firewall, AV, hardening), detection (telemetry, EDR), response (quarantine, isolation) and compliance (posture).
- Hash-based custom detections are precise but brittle; behaviour telemetry catches the variant the hash misses.
- Telemetry is useful only once it reaches a place where it can be correlated and retained.
- The access switch is part of endpoint security: it stops one compromised endpoint from attacking its neighbours.

> **ملاحظة:** الكشف المعتمد على البصمة (SHA-256) دقيق لكنه هش؛ أي تعديل بسيط في الملف يغيّر البصمة، لذلك نحتاج إلى مراقبة السلوك أيضاً.

## 14. Cleanup and Reset

1. PC1: `sudo nft flush ruleset` and restore the default `/etc/nftables.conf`; `sudo auditctl -D`; remove `/etc/rsyslog.d/90-forward.conf`, `/var/lib/clamav/lab-custom.hsb`, `/tmp/invoice-update.sh`, `/var/quarantine`; restart rsyslog, auditd, clamav-daemon (or revert the VM snapshot).
2. PC2: stop dnsmasq/macof, `sudo apt-get purge -y dnsmasq dsniff`.
3. SRV-LOG: disable imtcp and clear the test entries if required.
4. SW1: `clear port-security sticky`, `write erase` + `reload` without saving. GNS3: delete or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/14-network-security/labs/encor-lab-14-10-endpoint-security-fundamentals --replace`. CML: Stop → Wipe → Delete.
