# Lab 01-03 — Deploy Kaspersky Security Center Linux 16.x with PostgreSQL and Web Console, then Hunt Five Deployment Faults

**Scope:** Modern — Kaspersky Security Center Linux 16.x (the installation steps follow the KSC Linux 16.2 help article "Installing Kaspersky Security Center Linux", checked 2026-12-23) with KSC Web Console 16. Kaspersky also publishes a newer major Linux version; if you use it, follow its own installation article. Confirm supported distributions and DBMS versions on <https://support.kaspersky.com/KSCLinux/16.2/en-US/>.

| Item | Value |
|---|---|
| Lab ID | `ksc-lab-01-03-ksc-linux-deployment-fault-hunt` |
| Track / Module | Kaspersky — [01 Architecture and Deployment](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — second platform build plus a five-fault troubleshooting hunt |
| Difficulty | Expert |
| Estimated time | 210 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | KSC Linux 16.x + Web Console 16 with a learner-obtained Kaspersky trial licence; Ubuntu/Debian and PostgreSQL (free); Windows Server and Windows 11 evaluations (free); Cisco IOSv — details in section 3 |
| Exam mapping | Kaspersky official KSC administration training — KSC for Linux deployment and troubleshooting (no public exam code) |
| Validation status | Static review — scripts checked with shellcheck, nothing executed against a real KSC installation |

## 1. Objective

- Prepare a Linux host for KSC Linux: FQDN and reverse DNS, time sync, service accounts and group, PostgreSQL with the Administration Server and IAM databases.
- Install KSC Linux 16.x with `postinstall.pl`, install Web Console 16 with a response file, and open only the documented ports in `ufw`.
- Connect a Windows device to the Linux Administration Server and prove the connection with `klnagchk`.
- Build a repeatable health check (`kscl-health-check.sh`) and use it as the first diagnostic step.
- Diagnose five faults from evidence: DBMS stopped, host firewall deny on TCP 13000, IAM service stopped, loopback FQDN mapping in `/etc/hosts`, stale DNS A record.

## 2. Scenario

Corp's subsidiary wants KSC without a Windows Server licence for the
management server. The architect asks you to prove that KSC Linux can replace
the Windows pilot: same domain name system, same agents, Web Console only.
Because the subsidiary's operations team is new to KSC, the proof must include
a runbook: a health check script and a set of rehearsed failures, so that the
on-call engineer recognises each failure from its symptoms rather than by
guessing.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| R1 | Router between segments | Cisco IOSv 15.9 | 1 / 512 MB | 1 |
| DC01 | DC and DNS for `corp.example.com` | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| KSCL01 | KSC Linux 16.x, PostgreSQL, Web Console 16 | Ubuntu Server 22.04 LTS or Debian 12 (confirm against the KSC Linux 16.x requirements) | 4 / 8 GB / 80 GB | 1 |
| CL01 | Managed client and admin browser | Windows 11 Enterprise | 2 / 4 GB | 1 |
| LAB-SW, LAB-CL | Segment switches | Hyper-V private virtual switch / GNS3 Ethernet switch | — | 2 |

Software and licences (official sources only, where Kaspersky products are available in your country):

- `ksc64_<version>_amd64.deb` (KSC Linux), `ksc-web-console-<version>` package of the **same major version** (Web Console 16 for KSC Linux 16), Network Agent for Windows from the same distribution kit.
- A Kaspersky **trial licence** obtained by you. No keys, mirrors or activation workarounds are provided or allowed.
- Free: the Linux distribution, PostgreSQL from the distribution repositories, Windows Server and Windows 11 evaluations.

## 4. Topology

```mermaid
flowchart LR
    subgraph SRV["LAB-SW servers 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>AD DS, DNS<br/>kscl01 A + PTR"]
        KSCL01["KSCL01 10.0.100.30 eth0<br/>kladminserver_srv, kliam_srv<br/>PostgreSQL :5432 (local)<br/>Web Console :8080"]
    end
    R1["R1 IOSv<br/>Gi0/0 10.0.100.1<br/>Gi0/1 10.0.10.1"]
    subgraph CLI["LAB-CL clients 10.0.10.0/24"]
        CL01["CL01 10.0.10.51<br/>Network Agent, browser"]
    end
    DC01 ---|"Gi0/0"| R1
    KSCL01 ---|"Gi0/0"| R1
    R1 ---|"Gi0/1"| CL01
    CL01 -. "TCP 13000 agent, HTTPS 8080 console" .-> KSCL01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.100.1/24 | — | — | Server segment |
| R1 | GigabitEthernet0/1 | 10.0.10.1/24 | — | — | Client segment |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | DC, DNS |
| KSCL01 | eth0 | 10.0.100.30/24 | 10.0.100.1 | 10.0.100.10 | KSC Linux Administration Server |
| CL01 | Ethernet | 10.0.10.51/24 | 10.0.10.1 | 10.0.100.10 | Managed client |

`10.0.100.31` is used only as the "decommissioned server" address in Fault E; nothing is configured on it.

## 6. VLAN Table

Not applicable — two untagged virtual switches routed by R1 (VLAN 100 SERVERS and VLAN 10 USERS in a physical design, see the [addressing standard](../../../../docs/conventions/ADDRESSING-STANDARD.md)).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing between the segments |
| [scripts/kscl-health-check.sh](scripts/kscl-health-check.sh) | KSCL01 | Read-only health check: DNS, `/etc/hosts`, time, KSC and DBMS services, listening ports, `ufw`, disk |
| [scripts/kscl-fault.sh](scripts/kscl-fault.sh) | KSCL01 | Injects/restores faults `db`, `firewall`, `iam`, `hosts` (`--dry-run` supported) |
| [scripts/Invoke-KsclDnsFault.ps1](scripts/Invoke-KsclDnsFault.ps1) | DC01 | Injects/restores the stale A record fault (`-WhatIf` supported) |

## 8. Implementation Steps

### Task 1 — DNS and base OS

1. On DC01 create forward and reverse records (create the reverse zone `100.0.10.in-addr.arpa` first if it does not exist):

```powershell
Add-DnsServerPrimaryZone -NetworkId '10.0.100.0/24' -ReplicationScope Domain -ErrorAction SilentlyContinue
Add-DnsServerResourceRecordA -ZoneName corp.example.com -Name kscl01 -IPv4Address 10.0.100.30 -CreatePtr
```

2. On KSCL01 (Ubuntu example) set a static address with netplan (`/etc/netplan/50-lab.yaml`: address `10.0.100.30/24`, route via `10.0.100.1`, nameserver `10.0.100.10`, search `corp.example.com`), then:

```bash
sudo hostnamectl set-hostname kscl01.corp.example.com
sudo netplan apply
sudo timedatectl set-ntp true
getent hosts kscl01.corp.example.com     # must return 10.0.100.30, not 127.0.1.1
```

If `/etc/hosts` contains a `127.0.1.1 kscl01...` line created by the installer, change it to `10.0.100.30 kscl01.corp.example.com kscl01`.

### Task 2 — PostgreSQL, accounts and databases

1. Install PostgreSQL from the distribution repositories (`sudo apt install postgresql`) in a version the KSC Linux 16.x requirements list. Apply the server parameters from the help article *Configuring the PostgreSQL or Postgres Pro server for working with Kaspersky Security Center Linux* (memory and connection settings depend on the device count; do not copy values from blogs).
2. Create a DBMS account for KSC and set its password interactively (the password never appears on a command line or in shell history):

```bash
sudo -u postgres psql -c "CREATE ROLE kscdbadmin LOGIN CREATEDB;"
sudo -u postgres psql -c "\password kscdbadmin"
sudo -u postgres psql -c "CREATE DATABASE ksciamdb OWNER kscdbadmin;"
```

Check the rights required in the help topic about DBMS accounts for your version; grant no more than it lists.

3. Create the service accounts and group exactly as the 16.x installation article lists them:

```bash
sudo adduser ksc
sudo groupadd kladmins
sudo gpasswd -a ksc kladmins
sudo usermod -g kladmins ksc
sudo adduser ksciam
sudo gpasswd -a ksciam kladmins
sudo usermod -g kladmins ksciam
```

### Task 3 — Install the Administration Server

```bash
sudo apt-get install ./ksc64_<version>_amd64.deb
sudo /opt/kaspersky/ksc64/lib/bin/setup/postinstall.pl
```

Answer the prompts:

| Prompt | Answer in this lab |
|---|---|
| EULA and Privacy Policy | Read, then accept (`y`) |
| Installation mode | Standard |
| Administration Server address / SSL port | `kscl01.corp.example.com` / `13000` |
| Number of managed devices | `1` (1–100) |
| Security group / service account | `kladmins` / `ksc` |
| DBMS | `2` PostgreSQL, host `127.0.0.1`, port `5432`, database `kav`, login `kscdbadmin` (password typed at the prompt) |
| IAM | FQDN `kscl01.corp.example.com`, account `ksciam`, PostgreSQL, database `ksciamdb` (must differ from the server database) |
| Administrator account | Create `kscadmin` now; the password is typed at the prompt |

Then check the services the article lists:

```bash
systemctl status kladminserver_srv klnagent_srv klactprx_srv klwebsrv_srv kliam_srv --no-pager
```

### Task 4 — Web Console 16 and firewall

1. Create `/etc/ksc-web-console-setup.json` from the template in the help article *Kaspersky Security Center Web Console installation parameters* for 16.x: `address` = `kscl01.corp.example.com`, `port` = `8080`, and the `trusted` block for the Administration Server v16 on the same host (IAM host = the server FQDN). The field set differs between versions; copy it from the article for your build.
2. Install the Web Console package of the same major version (`sudo apt-get install ./ksc-web-console-<version>.deb`).
3. Open only the documented ports:

```bash
sudo ufw allow from 10.0.100.0/24 to any port 22 proto tcp
sudo ufw allow 13000/tcp            # Network Agents and secondary servers (TLS)
sudo ufw allow 13000/udp            # shutdown notifications from agents
sudo ufw allow from 10.0.10.0/24 to any port 8080 proto tcp   # Web Console from the admin network
sudo ufw allow from 10.0.100.0/24 to any port 8080 proto tcp
sudo ufw enable
sudo ufw status numbered
```

TCP 13299 stays closed from the network: the Web Console runs on the same host. Open it only for a remote Web Console or OpenAPI clients, scoped to their addresses.

4. From CL01 open `https://kscl01.corp.example.com:8080`, log on as `kscadmin`, add your trial licence, and run the Quick Start Wizard.

### Task 5 — Connect CL01 and baseline the health check

1. In the Web Console create a stand-alone Network Agent for Windows package (Discovery & deployment → Deployment & assignment → Installation packages) with server address `kscl01.corp.example.com`, install it on CL01, then on CL01:

```powershell
& (Join-Path ${env:ProgramFiles(x86)} 'Kaspersky Lab\NetworkAgent\klnagchk.exe')
```

2. On KSCL01 run the health check and save the healthy baseline:

```bash
sudo ./kscl-health-check.sh -f kscl01.corp.example.com -d postgresql | tee ~/kscl-baseline.txt
```

3. Take a checkpoint of all VMs named `kscl-healthy`.

### Task 6 — Fault hunt

Ask a partner to inject the faults one at a time (or inject them yourself
without reading section 11 first). Revert to `kscl-healthy` between faults if
the restore option does not bring the system back.

```bash
sudo ./kscl-fault.sh --list
sudo ./kscl-fault.sh --inject db --dry-run      # shows the commands
sudo ./kscl-fault.sh --inject db
```

```powershell
.\Invoke-KsclDnsFault.ps1 -Mode Inject -WhatIf   # on DC01, Fault E
```

For each fault write a short ticket: symptom seen by the user, first evidence,
root cause, fix and the line of the health check that would have caught it.

## 9. Verification

| Command (where) | Proves |
|---|---|
| `sudo ./kscl-health-check.sh` (KSCL01) | No FAIL lines: DNS forward/reverse, services active, 5432/13000/13299/8080 listening, ufw allows 13000/8080 |
| `systemctl status kladminserver_srv kliam_srv --no-pager` (KSCL01) | Administration Server and IAM running |
| `ss -ltnp \| grep -E ':(13000\|13299\|8080\|5432)\b'` (KSCL01) | Which process owns each port |
| `sudo ufw status numbered` (KSCL01) | Only the documented ports are open |
| `sudo -u postgres psql -c '\l'` (KSCL01) | Databases `kav` and `ksciamdb` exist |
| `klnagchk.exe` (CL01) | Agent uses `kscl01.corp.example.com`, SSL port 13000, connection OK |
| Browser `https://kscl01.corp.example.com:8080` (CL01) | Web Console logon works; CL01 visible in *Managed devices* |
| `Resolve-DnsName kscl01.corp.example.com` (CL01) | Clients resolve 10.0.100.30 |

## 10. Expected Output

Representative output; service names and formatting depend on the KSC Linux build.

```text
$ sudo ./kscl-health-check.sh -f kscl01.corp.example.com -d postgresql
OK    dns-forward                  kscl01.corp.example.com -> 10.0.100.30
OK    dns-reverse                  10.0.100.30 -> kscl01.corp.example.com
OK    etc-hosts                    no loopback mapping for kscl01
OK    time-sync                    NTP synchronized
OK    service:postgresql           active
OK    service:kladminserver_srv    active
OK    service:klnagent_srv         active
OK    service:klactprx_srv         active
OK    service:klwebsrv_srv         active
OK    service:kliam_srv            active
OK    listen:tcp/5432              DBMS
OK    listen:tcp/13000             Network Agents and secondary servers (TLS)
OK    listen:tcp/13299             Web Console / OpenAPI
OK    listen:tcp/8080              Web Console (browser)
OK    ufw:13000/tcp                allowed
OK    ufw:8080/tcp                 allowed
OK    disk:/var/opt/kaspersky      23% used
OK    disk:/var/lib/postgresql     11% used
```

With Fault A injected:

```text
FAIL  service:postgresql           inactive
FAIL  service:kladminserver_srv    activating
FAIL  listen:tcp/5432              DBMS not listening
FAIL  listen:tcp/13000             Network Agents and secondary servers (TLS) not listening
```

`ss` shows the `postgres` process on 5432 when the DBMS is healthy; with
PostgreSQL configured to listen only on `127.0.0.1`, that is the expected
local address.

## 11. Troubleshooting Scenarios

### Fault A — DBMS stopped (`kscl-fault.sh --inject db`)

- **Symptoms:** Web Console logon fails or shows the server as unavailable; agents lose connection after their next synchronization attempt.
- **Diagnose:** health check FAIL on `service:postgresql`, `listen:tcp/5432` and the KSC ports; `journalctl -u kladminserver_srv -n 50 --no-pager` shows database connection errors; `systemctl is-enabled postgresql` → `disabled`.
- **Root cause:** The Administration Server cannot run without its database.
- **Fix:** `sudo systemctl enable --now postgresql && sudo systemctl restart kladminserver_srv` (or `kscl-fault.sh --restore db`). In production also find out why the DBMS stopped (disk full, upgrade, OOM killer in `journalctl -k`).

### Fault B — Host firewall denies TCP 13000 (`--inject firewall`)

- **Symptoms:** Web Console works; CL01 becomes *not connected* (status updates stop); `klnagchk` on CL01 reports a connection error.
- **Diagnose:** On CL01 `Test-NetConnection kscl01.corp.example.com -Port 13000` → False while ping works. On KSCL01 `ss -ltn 'sport = :13000'` still shows the listener (the service is fine) and `sudo ufw status numbered` shows `[ 1] 13000/tcp DENY IN Anywhere` above the allow rule.
- **Root cause:** ufw evaluates rules in order; the inserted DENY wins over the later ALLOW.
- **Fix:** `sudo ufw delete deny 13000/tcp`; recheck the rule order.

### Fault C — IAM service stopped (`--inject iam`)

- **Symptoms:** Web Console 16 shows the logon page but logon fails; agents remain connected (the agent path does not use IAM).
- **Diagnose:** health check FAIL on `service:kliam_srv`; `journalctl -u kliam_srv` for the reason; agents still OK in `klnagchk`.
- **Root cause:** In KSC Linux 16.x the IAM component handles Web Console authentication (that is why the installation asks for an IAM account and a separate IAM database). Confirm the component's role in the 16.x help for your build.
- **Fix:** `sudo systemctl start kliam_srv`; check that it is enabled at boot.

### Fault D — FQDN mapped to loopback in `/etc/hosts` (`--inject hosts`)

- **Symptoms:** Often none immediately — this is a latent fault. The health check shows `FAIL dns-forward ... resolves to loopback` and `WARN etc-hosts`.
- **Diagnose:** `getent hosts kscl01.corp.example.com` returns `127.0.1.1`; `hostname -f` may still look right.
- **Root cause:** Debian/Ubuntu installers add a `127.0.1.1 <hostname>` line. Anything on the server that resolves its own name (installation-package creation, certificates and connection addresses written during setup or reconfiguration) can pick up the loopback address and hand it to agents.
- **Fix:** `sudo ./kscl-fault.sh --restore hosts` or edit `/etc/hosts` to map the FQDN to 10.0.100.30. Always run the health check before `postinstall.pl` and before creating installation packages.

### Fault E — Stale DNS record (`Invoke-KsclDnsFault.ps1 -Mode Inject` on DC01)

- **Symptoms:** After `Clear-DnsClientCache` on CL01, the agent stops connecting and the Web Console URL times out from CL01, while everything is healthy on KSCL01 (health check uses local resolution, so check `dns-forward` from the client side too).
- **Diagnose:** On CL01 `Resolve-DnsName kscl01.corp.example.com` → 10.0.100.31; `Test-NetConnection 10.0.100.30 -Port 13000` → True (the server is fine at its real address).
- **Root cause:** The name agents use points to an address where no server runs. Agents store the server **name**, so DNS is part of the management path.
- **Fix:** `.\Invoke-KsclDnsFault.ps1 -Mode Restore`; on CL01 `Clear-DnsClientCache` and restart the Network Agent service (`Restart-Service klnagent`).

## 12. Final Solution

- KSCL01 (10.0.100.30, `kscl01.corp.example.com`, A and PTR on DC01) runs KSC Linux 16.x with services `kladminserver_srv`, `klnagent_srv`, `klactprx_srv`, `klwebsrv_srv`, `kliam_srv`; PostgreSQL local with databases `kav` and `ksciamdb`; service accounts `ksc` and `ksciam` in group `kladmins`.
- Web Console 16 on `https://kscl01.corp.example.com:8080`; ufw allows TCP/UDP 13000 from anywhere in the lab, 8080 from the client and server segments, SSH from the server segment; 13299 not exposed.
- CL01 is managed through TCP 13000; the health check returns no FAIL lines and is the first step of the runbook.
- R1 routes the two segments ([R1.cfg](configs/final/R1.cfg)).

## 13. Lessons Learned

- Most "KSC is broken" incidents on Linux are platform issues: DBMS, firewall order, name resolution. A scripted health check finds them in seconds.
- Read rules in order: an inserted ufw DENY above an ALLOW silently wins.
- KSC Linux 16.x has more moving parts than the Windows edition (IAM service and database, Web Console of the same major version). Include them in monitoring.
- Fix `/etc/hosts` before installation; latent faults are the most expensive ones because they surface later in agent packages.
- Agents follow a DNS name. Keep A and PTR records correct and treat DNS changes for the Administration Server as change-managed.

## 14. Cleanup and Reset

1. Restore all injected faults: `sudo ./kscl-fault.sh --restore all` on KSCL01 and `.\Invoke-KsclDnsFault.ps1 -Mode Restore` on DC01; or revert all VMs to `kscl-healthy`.
2. To remove the lab completely: uninstall Network Agent from CL01, then on KSCL01 `sudo apt-get remove ksc-web-console ksc64` (check the exact package names with `dpkg -l | grep -i ksc`), drop the databases (`sudo -u postgres psql -c 'DROP DATABASE kav;'` and `... DROP DATABASE ksciamdb;`), drop the role `kscdbadmin`, delete users `ksc`, `ksciam` and group `kladmins`, and reset ufw (`sudo ufw reset`).
3. On DC01 remove the records: `Remove-DnsServerResourceRecord -ZoneName corp.example.com -Name kscl01 -RRType A -Force` and the matching PTR record.
4. Delete the KSCL01 VM and the checkpoint `kscl-healthy`, or reset the GNS3 project. The trial licence stays tied to this installation.
