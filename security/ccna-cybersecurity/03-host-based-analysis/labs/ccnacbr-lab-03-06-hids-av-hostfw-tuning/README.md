# Lab 03-06 — Troubleshooting Endpoint Protection: Host Firewall, Antivirus, YARA and FIM

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-03-06-hids-av-hostfw-tuning` |
| Track / Module | Security — CCNA Cybersecurity — [03 Host-Based Analysis](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V (one Ubuntu VM, root) |
| Requirements | Ubuntu 24.04 with nftables, iproute2, netcat-openbsd, ClamAV, YARA, Python 3 (all free) |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 3.1.a, 3.1.b, 3.1.c, 3.5 |
| Validation status | Static review — every script was run here (nftables in network namespaces, ClamAV 1.5.5, YARA 4.5.4); section 10 is real output |

## 1. Objective

- Test endpoint controls by measurement instead of by reading their configuration.
- Troubleshoot a host-based firewall: default policy, first-match rule order, log-without-drop, log flooding.
- Troubleshoot antimalware: signature database format, scan exclusions; tune YARA rules for variants without over-matching.
- Troubleshoot HIDS file integrity monitoring scope; interpret the command-line output of each tool (3.5).

**Success criteria (measurable):** with `configs/initial` the tests show 7/7 ports open, 0 AV hits, 0 YARA hits, 1 FIM change; with your
fixed configuration exactly: SSH from admin only, HTTP from both, MySQL from none, outbound 4444 blocked; 2 AV hits, 3 YARA hits,
3 FIM changes; all nine faults (answer key) documented.

## 2. Scenario

After an intrusion on LNX1 the vendor's report said "all controls active". Yet the firewall did not stop SSH from the user VLAN, the
antivirus found nothing and the HIDS reported only an sshd_config change. You have the configuration exactly as it was and a fake
endpoint tree that reproduces the attacker's changes. Prove why each control failed and fix it.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| LNX1 | Runs the namespace firewall test and the scanners | Ubuntu 24.04 | Yes | 1 |

## 4. Topology

`fw_test.sh` builds this inside LNX1 with network namespaces and veth pairs:

```mermaid
flowchart LR
    ADM["ns labadmin<br/>10.20.99.15"] ---|"veth va/vb"| H["ns lablnx1 (ruleset under test)<br/>10.20.99.31 / 10.20.10.31<br/>listeners 22, 80, 3306"]
    USR["ns labuser<br/>10.20.10.55"] ---|"veth vc/vd"| H
    H -.->|"outbound test tcp/4444"| ADM
```

## 5. IP Addressing Table

| Namespace | Interface | Address |
|---|---|---|
| lablnx1 | va / vc | 10.20.99.31/24 / 10.20.10.31/24 |
| labadmin | vb | 10.20.99.15/24 |
| labuser | vd | 10.20.10.55/24 |

## 6. VLAN Table

Not applicable (the two subnets stand for the admin and user VLANs).

## 7. Configuration Files

| File | Initial (faulty) | Final |
|---|---|---|
| Host firewall | [configs/initial/lnx1-hostfw.nft](configs/initial/lnx1-hostfw.nft) | [configs/final/lnx1-hostfw.nft](configs/final/lnx1-hostfw.nft) |
| ClamAV hash DB | [configs/initial/lab.hsb](configs/initial/lab.hsb) | [configs/final/lab.hsb](configs/final/lab.hsb) |
| Scanner settings | [configs/initial/scan.conf](configs/initial/scan.conf) | [configs/final/scan.conf](configs/final/scan.conf) |
| YARA rules | [configs/initial/lab.yar](configs/initial/lab.yar) | [configs/final/lab.yar](configs/final/lab.yar) |
| FIM watched paths | [configs/initial/fim-paths.txt](configs/initial/fim-paths.txt) | [configs/final/fim-paths.txt](configs/final/fim-paths.txt) |

Scripts: [scripts/fw_test.sh](scripts/fw_test.sh), [scripts/build_endpoint.py](scripts/build_endpoint.py), [scripts/scan.sh](scripts/scan.sh),
[scripts/fim.py](scripts/fim.py). Answer key: [answer-key/ANSWER-KEY.md](answer-key/ANSWER-KEY.md).

## 8. Implementation Steps

**Task 1 — Install.** `sudo apt install -y nftables iproute2 netcat-openbsd clamav yara python3`. Copy `configs/initial` to `configs/work`
— you will fix `configs/work` and keep `initial` for comparison.

**Task 2 — Measure the firewall (3.1.c).** `sudo bash scripts/fw_test.sh configs/work/lnx1-hostfw.nft`. Compare with the design: SSH only from
10.20.99.0/24, HTTP from anywhere, nothing else inbound, outbound 4444 blocked. Read the ruleset top-down as the kernel does (first
matching verdict wins) and find every reason a probe is open. Fix and re-run until the result matches the design.

**Task 3 — Build the endpoint and baseline FIM.**

```bash
python3 scripts/build_endpoint.py ep
python3 scripts/fim.py baseline ep configs/work/fim-paths.txt ep.fimdb-work
python3 scripts/build_endpoint.py ep --attack
```

**Task 4 — Scan as handed over (3.1.a, 3.1.b).** `bash scripts/scan.sh configs/work ep`. Six attacker changes exist; how many did each tool find?

**Task 5 — Antivirus faults.** Compare `sha256sum ep/home/ops/Downloads/eicar.com` and `stat -c %s` with the line in `lab.hsb`. Read `scan.conf`.
Fix both and re-scan. Explain why attackers like `/tmp`, `/var/tmp`, `/dev/shm` and user `AppData`.

**Task 6 — YARA faults.** `yara -s configs/work/lab.yar ep/var/tmp/upd.ps1` and `yara -s ... ep/home/ops/Downloads/eicar.com`. Find out at which offset
the EICAR string sits (`grep -bo EICAR ep/home/ops/Downloads/eicar.com`) and why `filesize < 2KB and all of them` misses the variant. Rewrite
the downloader rule so it catches both WebClient and HttpClient forms without matching every PowerShell script (test it against
`/usr/share` with `yara -r ... /usr/share 2>/dev/null | head`).

**Task 7 — FIM scope.** Add the missing paths, re-baseline on a fresh tree (`rm -rf ep ep.fimdb-*` and repeat Task 3), and re-scan.

**Task 8 — Logs that lie.** In the initial ruleset, the last input rule logs `HOSTFW-DROP` and the output rule logs `HOSTFW-OUT-BLOCK`.
What did those log lines actually mean? What would a HIDS rule built on those prefixes have told the SOC?

## 9. Verification

| Check | Command | Pass condition |
|---|---|---|
| Firewall | `sudo bash scripts/fw_test.sh configs/work/lnx1-hostfw.nft` | 22 admin open / user blocked; 80 open both; 3306 blocked both; 4444 out blocked |
| Syntax | `sudo nft -c -f configs/work/lnx1-hostfw.nft` | Exit 0, no output |
| AV | `bash scripts/scan.sh configs/work ep` | Both EICAR copies FOUND |
| YARA | same | `upd.ps1` and both EICAR copies matched; no hits in `/usr/share` |
| FIM | same | ADDED cron.d/sync, ADDED sudoers.d/90-ops, MODIFIED sshd_config |

## 10. Expected Output

As run here:

```text
$ sudo bash scripts/fw_test.sh configs/initial/lnx1-hostfw.nft
test                       result
admin -> lnx1 tcp/22       open
user  -> lnx1 tcp/22       open
admin -> lnx1 tcp/80       open
user  -> lnx1 tcp/80       open
admin -> lnx1 tcp/3306     open
user  -> lnx1 tcp/3306     open
lnx1  -> admin tcp/4444    open

$ sudo bash scripts/fw_test.sh configs/final/lnx1-hostfw.nft
test                       result
admin -> lnx1 tcp/22       open
user  -> lnx1 tcp/22       blocked
admin -> lnx1 tcp/80       open
user  -> lnx1 tcp/80       open
admin -> lnx1 tcp/3306     blocked
user  -> lnx1 tcp/3306     blocked
lnx1  -> admin tcp/4444    blocked

$ bash scripts/scan.sh configs/initial ep
== ClamAV (custom DB configs/initial/lab.hsb, excludes: /var/tmp)
== YARA (configs/initial/lab.yar)
== FIM (watched paths: etc/ssh )
MODIFIED etc/ssh/sshd_config

$ bash scripts/scan.sh configs/final ep
== ClamAV (custom DB configs/final/lab.hsb, excludes: none)
var/tmp/.cache-upd.com: LAB.EICAR.TestFile.UNOFFICIAL FOUND
home/ops/Downloads/eicar.com: LAB.EICAR.TestFile.UNOFFICIAL FOUND
== YARA (configs/final/lab.yar)
LAB_PowerShell_Downloader var/tmp/upd.ps1
LAB_EICAR_Test_File home/ops/Downloads/eicar.com
LAB_EICAR_Test_File var/tmp/.cache-upd.com
== FIM (watched paths: etc/ssh etc/sudoers.d etc/cron.d )
ADDED    etc/cron.d/sync
ADDED    etc/sudoers.d/90-ops
MODIFIED etc/ssh/sshd_config
```

The kernel log lines (`HOSTFW-...`) may not be visible inside containers; on a VM read them with `journalctl -k`.

## 11. Troubleshooting Scenarios

The nine planted faults are listed in the [answer key](answer-key/ANSWER-KEY.md). Environment issues:

| Symptom | Cause | Fix |
|---|---|---|
| `Cannot create namespace` / `Operation not permitted` | Not root | `sudo` |
| Every probe `blocked`, even with an empty ruleset | veth not up or wrong address | `sudo ip -n lablnx1 addr` while the script runs (add `sleep 60` before cleanup) |
| `clamscan` takes minutes | Official databases loaded too | Use only `-d configs/work/lab.hsb` as the script does |
| YARA `error: syntax error` | Edited rule | `yara configs/work/lab.yar /dev/null` |

## 12. Final Solution

Apply `configs/final/*`. Firewall: policy drop, only the admin-scoped SSH rule, HTTP open, rate-limited drop log, outbound 4444 dropped.
AV: correct `hash:size:name`, no exclusion of world-writable paths. YARA: offset range for EICAR, alternative strings and a realistic size
limit for the downloader. FIM: sshd, sudoers.d and cron.d watched (real-time on a Wazuh agent).

## 13. Lessons Learned

- Test controls with traffic and test files; configuration review alone misses first-match and policy mistakes.
- A log prefix is not a verdict — name logs after what the rule really does.
- Exclusions are attacker real estate; review them like firewall rules.
- Rules should describe behaviour with alternatives, not one sample's exact strings and size.

## 14. Cleanup and Reset

1. `fw_test.sh` deletes its namespaces on exit; if interrupted: `for n in lnx1 admin user; do sudo ip netns del lab$n; done`.
2. `rm -rf ep ep.fimdb-* configs/work`.
3. Nothing was loaded into the host's own firewall (rules live only in the test namespace).
