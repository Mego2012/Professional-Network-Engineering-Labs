# Lab 20-02 — Configuration Management: Archive, TFTP/SCP Backup, Restore and Rollback

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-20-02-config-backup-restore-rollback` |
| Track / Module | CCNA — [20 Router Fundamentals](../../README.md) (supplementary) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 (CML reference image; CML-Free uses IOL-XE), Ubuntu Server 22.04/24.04 with `tftpd-hpa` and `openssh-server` (free). 3 nodes — fits CML-Free. Packet Tracer cannot run this lab |
| Exam mapping | Supplementary — supports CCNA 200-301 v1.1 1.1.a; practises 4.9 (TFTP/FTP) |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Prepare a Linux lab server as a TFTP and SCP backup target.
- Back up running configurations off-box with TFTP and with SCP, and pull a file from the router acting as an SCP server.
- Configure a **local** rotating archive (R2) and a **remote** archive to TFTP (R1), both triggered by `write memory`, plus configuration change logging.
- Compare two configuration versions with `show archive config differences`.
- Protect a risky change with `configure terminal revert timer` and confirm or let it roll back.
- Rebuild an erased router from an off-box backup with `configure replace`, and roll back an unwanted change to an archived version.
- Explain why copying a file to `running-config` merges while `configure replace` replaces.

## 2. Scenario

The branch router R2 was rebuilt from memory last year after a technician erased it
by mistake, and it took a day. Management now requires that every router has an
off-box backup, keeps the last five versions of its configuration, logs who changed
what, and that any change made over the WAN can roll itself back if it cuts the
engineer off. A small Linux server (SRV1) in the head-office server LAN is the backup
target. You implement the policy and then rehearse a full rebuild of R2.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1 | Head-office router, SCP server, remote archive | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| R2 | Branch router, local archive | Cisco IOSv 15.9 (CML-Free: IOL-XE) | 1 |
| SRV1 | Backup server (TFTP UDP 69, SCP TCP 22) | Ubuntu Server 22.04/24.04 VM or container, `tftpd-hpa`, `openssh-server` | 1 |

Licensing and images: IOSv is a CML reference-platform image; GNS3/EVE-NG need a
legally obtained image. Ubuntu Server and both packages are free. In CML, an Ubuntu
node with Internet access (external connector) is needed once to install the packages.

> **Platform notes:** IOSv writes to `flash0:`. **IOL / IOL-XE** (CML-Free) uses
> `unix:` as its writable file system — replace `flash0:` with `unix:` in the commands
> and in R2's `archive path`. Packet Tracer has a TFTP server but supports neither
> `archive`, `configure replace` nor an SCP client, so it is not listed.

## 4. Topology

```mermaid
flowchart LR
    R2["R2 (branch)<br/>Lo0 10.0.0.2/32<br/>local archive flash0:archive"] -- "Gi0/0 .2 — 10.255.12.0/30 — Gi0/0 .1" --- R1["R1 (head office)<br/>Lo0 10.0.0.1/32<br/>SCP server, remote archive"]
    R1 -- "Gi0/1 .1 — 10.0.100.0/24 — eth0 .10" --- SRV1["SRV1 backup server<br/>10.0.100.10<br/>tftpd-hpa /srv/tftp<br/>sshd user backup"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Loopback0 | 10.0.0.1/32 | Identity |
| R1 | Gi0/0 | 10.255.12.1/30 | P2P to R2 |
| R1 | Gi0/1 | 10.0.100.1/24 | Server LAN (gateway of SRV1) |
| R2 | Loopback0 | 10.0.0.2/32 | Identity |
| R2 | Gi0/0 | 10.255.12.2/30 | P2P to R1; default route via 10.255.12.1 |
| SRV1 | eth0 | 10.0.100.10/24, GW 10.0.100.1 | TFTP root `/srv/tftp`, SCP user `backup` |

## 6. VLAN Table

Not applicable — routed point-to-point and server links only; no switches.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| SRV1 | Built with the commands in Task 1 (no configuration file) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build the backup server (SRV1, Ubuntu).**

```bash
sudo ip addr add 10.0.100.10/24 dev eth0        # or a netplan file for persistence
sudo ip route add default via 10.0.100.1
sudo apt-get install -y tftpd-hpa openssh-server
sudo sed -i 's/^TFTP_OPTIONS=.*/TFTP_OPTIONS="--secure --create"/' /etc/default/tftpd-hpa
sudo mkdir -p /srv/tftp/archive
sudo chown -R tftp:tftp /srv/tftp
sudo systemctl restart tftpd-hpa
sudo adduser backup                              # choose a lab-only password when prompted
```

`--create` lets clients upload new files; without it TFTP only overwrites files that
already exist. `--secure` locks clients inside `/srv/tftp`. TFTP has no
authentication, so keep it on an isolated management or server network.

**Task 2 — Base configuration.** Paste each router's final configuration **up to,
but not including, the `archive` block**, then on both routers:

```text
crypto key generate rsa modulus 2048
R2# mkdir flash0:archive
```

Verify `ping 10.0.100.10` from R1 and from R2.

**Task 3 — Manual off-box backup with TFTP.**

```text
R1# copy running-config tftp://10.0.100.10/R1-confg
R2# copy running-config tftp://10.0.100.10/R2-confg
```

`ip tftp source-interface` fixes the source address so the server sees a predictable
client. On SRV1 check `ls -l /srv/tftp`.

**Task 4 — Encrypted backup with SCP (router as client).**

```text
R2# copy running-config scp://backup@10.0.100.10/R2-confg-scp
Address or name of remote host [10.0.100.10]?
Destination username [backup]?
Destination filename [R2-confg-scp]?
Password:
```

The file lands in the home directory of `backup`. SCP authenticates the user and
encrypts the file; TFTP does neither.

**Task 5 — Router as SCP server (pull model).** R1 already has `aaa new-model`,
`aaa authorization exec default local` and `ip scp server enable` in its baseline.
Save a copy locally and pull it from SRV1:

```text
R1# copy running-config flash0:R1-pull.cfg
```

```bash
backup@srv1:~$ scp -O netadmin@10.0.100.1:flash0:R1-pull.cfg ./R1-pull.cfg
```

`-O` forces the classic SCP protocol: OpenSSH 9.0 and later use SFTP by default, which
the IOS SCP server does not speak.

**Task 6 — Change logging and archives.** Paste the `archive` block of each final
config. R2 keeps up to five versions in `flash0:archive`; R1 sends a time-stamped copy
to `/srv/tftp/archive` on every `write memory` and every 24 hours. Then:

```text
R2# write memory
R2# configure terminal
R2(config)# interface Loopback0
R2(config-if)# description Branch identity - changed by netadmin
R2(config-if)# end
R2# write memory
R2# show archive
R2# show archive log config all
R2# show archive config differences flash0:archive/R2-1 system:running-config
R1# write memory
```

On SRV1, `ls /srv/tftp/archive` shows R1's archive file.

**Task 7 — Safe change with a revert timer.** From an SSH session on R1 to R2
(`ssh -l netadmin 10.0.0.2`), make a change that cuts you off:

```text
R2# configure terminal revert timer 3
R2(config)# no ip route 0.0.0.0 0.0.0.0 10.255.12.1
R2(config)# end
```

Your session stops responding. After three minutes R2 restores the archived
configuration and logs a rollback message; reconnect and verify the default route is
back. Repeat with a harmless change and finish with `configure confirm` to keep it.
`configure revert now` rolls back immediately; `configure revert timer 10` extends the timer.

**Task 8 — Disaster rehearsal: rebuild R2 from SRV1.**

First refresh the off-box copy so it contains the archive block from Task 6, then
erase:

```text
R2# copy running-config tftp://10.0.100.10/R2-confg
R2# write erase
R2# reload                                ! answer "no" to saving
```

R2 returns with a blank configuration. Give it just enough to reach the server:

```text
Router(config)# interface GigabitEthernet0/0
Router(config-if)# ip address 10.255.12.2 255.255.255.252
Router(config-if)# no shutdown
Router(config-if)# exit
Router(config)# ip route 0.0.0.0 0.0.0.0 10.255.12.1
Router(config)# end
Router# copy tftp://10.0.100.10/R2-confg flash0:R2-restore.cfg
Router# configure replace flash0:R2-restore.cfg list
Router# write memory
Router# crypto key generate rsa modulus 2048
```

(On IOL use `unix:`; on a physical ISR use `flash:` or `bootflash:` — check
`show file systems`.) `configure replace` removes anything not in the file and prints
each command it applies with `list`. `write erase` also erased the RSA keys, so
generate them again. Recreate `flash0:archive` if you deleted it.

**Task 9 — Roll back an unwanted change.** On R2 add a wrong static route
(`ip route 192.168.99.0 255.255.255.0 Null0`), then roll back to the latest archived
version:

```text
R2# show archive
R2# configure replace flash0:archive/R2-<n> list
```

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `ls -l /srv/tftp /srv/tftp/archive ~backup` | SRV1 | TFTP, remote-archive and SCP backups exist |
| `show archive` | R1, R2 | Archive path, list of archived files and the next file name (R2: up to 5, oldest overwritten) |
| `show archive log config all` | R2 | Each configuration command with the user and session that entered it |
| `show archive config differences flash0:archive/R2-1 system:running-config` | R2 | Contextual diff between an archived and the running configuration |
| `show logging \| include PARSER\|ROLLBACK\|CONFIG` | R2 | Syslog messages for logged commands and the revert-timer rollback |
| `show running-config \| include ip route` | R2 | Default route restored after the revert; Null0 route gone after Task 9 |
| `show file systems` | both | Name and free space of the writable file system |
| `show ip ssh` | R1 | SSH v2 enabled (required for the SCP server) |

## 10. Expected Output

Representative output (file names, sizes and times will differ):

```text
R2# show archive
The maximum archive configurations allowed is 5.
There are currently 2 archive configurations saved.
The next archive file will be named flash0:archive/R2-3
 Archive #  Name
   1        flash0:archive/R2-1
   2        flash0:archive/R2-2 <- Most Recent
   3
   4
   5
```

```text
R2# show archive log config all
 idx   sess           user@line      Logged command
    1     1        netadmin@vty0     |interface Loopback0
    2     1        netadmin@vty0     | description Branch identity - changed by netadmin
```

```text
R2# show archive config differences flash0:archive/R2-1 system:running-config
Contextual Config Diffs:
interface Loopback0
 +description Branch identity - changed by netadmin
interface Loopback0
 -description Management and router identity
```

```text
R2# copy running-config tftp://10.0.100.10/R2-confg
Address or name of remote host [10.0.100.10]?
Destination filename [R2-confg]?
!!
1842 bytes copied in 0.312 secs (5904 bytes/sec)
```

```text
R2# configure replace flash0:R2-restore.cfg list
This will apply all necessary additions and deletions
to replace the current running configuration with the
contents of the specified configuration file, which is
assumed to be a complete configuration, not a partial
configuration. Enter Y if you are sure you want to proceed. ? [no]: y
!Pass 1
!List of Commands:
hostname R2
...
end
Total number of passes: 1
Rollback Done
```

## 11. Troubleshooting Scenarios

**Fault A — TFTP upload fails with "No such file or directory"**

- *Break it:* on SRV1 set `TFTP_OPTIONS="--secure"` (remove `--create`) and restart `tftpd-hpa`.
- *Symptoms:* `copy running-config tftp://10.0.100.10/R2-new` fails with `%Error opening tftp://10.0.100.10/R2-new (No such file or directory)`; overwriting an existing file still works.
- *Diagnose:* `journalctl -u tftpd-hpa` on SRV1; `debug tftp events` on the router (lab only).
- *Root cause:* tftpd-hpa refuses to create new files without `--create`.
- *Fix:* restore `--create`, restart the service.

**Fault B — SCP from the router fails to negotiate**

- *Break it:* use an Ubuntu 24.04 server with its default SSH settings.
- *Symptoms:* `%SSH-3-NO_MATCH: No matching kex algorithm` or `hostkey algorithm` errors on the router or `Unable to negotiate` on the server log.
- *Diagnose:* `debug ip ssh client` (lab only); `journalctl -u ssh` on SRV1.
- *Root cause:* older IOS releases offer only SHA-1-based key exchange or host-key algorithms that recent OpenSSH no longer enables by default.
- *Fix (lab only):* on SRV1 add `KexAlgorithms +diffie-hellman-group14-sha1` and `HostKeyAlgorithms +ssh-rsa` to `/etc/ssh/sshd_config` and restart `ssh`; in production, upgrade IOS instead of weakening the server.

**Fault C — Archive does not rotate**

- *Break it:* on R2 `delete /force /recursive flash0:archive` and `write memory`.
- *Symptoms:* `%ARCHIVE_CONFIG-...` error or no new file in `show archive`.
- *Diagnose:* `dir flash0:`, `show archive`.
- *Fix:* `mkdir flash0:archive`, then `write memory` again.

**Fault D — Restore leaves old commands behind**

- *Break it:* on R2 add `ip route 192.168.99.0 255.255.255.0 Null0`, then `copy tftp://10.0.100.10/R2-confg running-config`.
- *Symptoms:* the Null0 route is still present after the "restore".
- *Root cause:* copying into `running-config` merges.
- *Fix:* stage the file in flash and use `configure replace`.

## 12. Final Solution

R1 and R2 are backed up off-box over TFTP and SCP. R2 archives up to five versions to
`flash0:archive` on every `write memory`; R1 archives a time-stamped copy to
`tftp://10.0.100.10/archive/` on every save and daily. Both log configuration
commands with the user name (`archive log config`, keys hidden). R1 is also an SCP
server for pull-based backups. A revert timer protects remote changes, and a full
rebuild of R2 from SRV1 with `configure replace` has been rehearsed.
Complete configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg).

## 13. Lessons Learned

- A backup that is only on the router itself is not a backup — keep an off-box copy.
- TFTP is quick but unauthenticated and clear text; use SCP for anything that leaves a lab.
- `copy file running-config` merges; `configure replace` replaces. Choose deliberately.
- `archive` gives you versioning and the prerequisite for revert timers and `configure replace` to archived files.
- `write erase` also removes RSA keys: SSH needs new keys after a rebuild.
- Rehearse the rebuild before you need it; time it and write the steps down.

> **ملاحظة:** النسخ إلى الـ running-config يدمج الإعدادات ولا يحذف الأسطر القديمة، أما `configure replace` فيجعل الإعداد مطابقاً للملف تماماً.

## 14. Cleanup and Reset

1. On R2: `delete /force /recursive flash0:archive`, `delete flash0:R2-restore.cfg`; on R1: `delete flash0:R1-pull.cfg`.
2. Remove the `archive` blocks (`no archive`) and `ip scp server enable` if the routers will be reused.
3. On SRV1: `sudo rm -rf /srv/tftp/* ~backup/R2-confg-scp ~backup/R1-pull.cfg`; revert any `sshd_config` weakening from Fault B and restart `ssh`; optionally `sudo deluser --remove-home backup`.
4. Full reset: `write erase` and `reload` without saving on R1 and R2; `crypto key zeroize rsa` if you keep the running image.
5. GNS3: stop the nodes and delete the project, or rebuild it clean with `python3 tools/gns3_lab.py build ccna/20-router-fundamentals/labs/ccna-lab-20-02-config-backup-restore-rollback --replace`. CML: Stop → Wipe → Delete the lab.
