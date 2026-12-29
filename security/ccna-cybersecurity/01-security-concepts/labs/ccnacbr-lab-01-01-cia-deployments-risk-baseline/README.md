# Lab 01-01 — CIA, Security Deployments, Risk Register and Defense in Depth

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-01-01-cia-deployments-risk-baseline` |
| Track / Module | Security — CCNA Cybersecurity — [01 Security Concepts](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | VirtualBox, VMware Workstation, Hyper-V (GNS3 with QEMU VMs optional) |
| Requirements | 2 × Ubuntu Server 24.04 LTS (free); nginx, nftables, ClamAV, auditd, rsyslog, Docker from the Ubuntu archive; EICAR test file; one-time Internet access for downloads |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 1.1, 1.2.a–f, 1.4.a–d, 1.5 |
| Validation status | Static review — server build steps not executed in a live lab. `risk_register.py` was executed while writing the lab; its output below is real |

## 1. Objective

- Classify security events by the **CIA** property (or properties) they violate (1.1).
- Build and inventory a server that carries **network, endpoint and application** controls, plus **log management**
  and a **container**, and state what each deployment can and cannot see (1.2.a, 1.2.d, 1.2.e).
- Compare an **agent-style** local view with an **agentless** remote check (1.2.b).
- Demonstrate the strength and the limit of **signature-based (legacy) antivirus** with the EICAR test file (1.2.c).
- Map responsibilities for the same workload in IaaS, PaaS and SaaS (**cloud** shared responsibility) (1.2.f).
- Write a scored **risk register** that separates asset, threat, vulnerability and exploit, and choose a treatment
  (1.4.a–d).
- Map every control to a **defense-in-depth** layer and find the missing layer (1.5).

## 2. Scenario

A small online shop runs its site on one Ubuntu server, SRV-WEB01. The owner asks the new part-time SOC analyst
(you) for a one-page "security baseline": which controls exist, what each one protects, what the top risks are and
what to do about them. You build the server in your lab first, exactly as production will be, and document it.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Free option | Qty |
|---|---|---|---|---|---|
| SRV-WEB01 | Web server with layered controls | Ubuntu Server 24.04 LTS | 2 / 2 GB | Yes | 1 |
| LOG01 | Log collector and analyst host | Ubuntu Server 24.04 LTS | 1 / 1 GB | Yes | 1 |
| LAB-SW | Isolated virtual network | Host-only / internal network or GNS3 Ethernet switch | — | Yes | 1 |

Give SRV-WEB01 a temporary second NAT adapter for the build (packages, ClamAV signatures, container image, EICAR);
remove it before Task 3.

## 4. Topology

```mermaid
flowchart LR
    LOG01["LOG01<br/>10.0.100.50/24<br/>rsyslog receiver TCP 514<br/>SSH client (agentless checks)"] --- SW(("LAB-SW<br/>10.0.100.0/24"))
    WEB["SRV-WEB01<br/>10.0.100.10/24<br/>nftables · nginx :80 · container :8080<br/>ClamAV · auditd · AppArmor"] --- SW
    WEB -. "syslog TCP 514" .-> LOG01
    LOG01 -. "SSH 22 (agentless check)" .-> WEB
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| SRV-WEB01 | ens3 | 10.0.100.10/24 | Web server (HTTP 80, container 8080, SSH 22 from LOG01 only) |
| LOG01 | ens3 | 10.0.100.50/24 | Log collector / analyst |

## 6. VLAN Table

Not applicable — one isolated flat segment. In production SRV-WEB01 would sit in a DMZ VLAN, which is one of the
layers you will list as missing in Task 7.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/build-web01.sh](scripts/build-web01.sh) | SRV-WEB01 (root) | Installs and configures nftables, ClamAV, auditd rules, rsyslog forwarding, a hardened nginx container |
| [scripts/agentless-check.sh](scripts/agentless-check.sh) | LOG01 | Posture check over SSH, nothing installed on the target |
| [scripts/risk_register.py](scripts/risk_register.py) | LOG01 or any Python 3 host | Scores and validates the risk register, prints a heat map and residual risk |
| [data/cia-events.csv](data/cia-events.csv) / [data/cia-answer-key.csv](data/cia-answer-key.csv) | — | CIA classification exercise and key |
| [data/risk-register.csv](data/risk-register.csv) | — | Starting risk register (eight risks) |

## 8. Implementation Steps

**Task 1 — CIA classification (1.1)**

1. Open `data/cia-events.csv`. For each event write the property or properties violated and one sentence why.
2. Compare with `data/cia-answer-key.csv`. Discuss E04 (three properties), E07 (no attacker needed) and E10 (a
   security control abused against availability).

**Task 2 — Build SRV-WEB01 and LOG01 (1.2.a, 1.2.d, 1.2.e)**

1. Install Ubuntu Server on both VMs with static addresses from section 5 (netplan) and an `analyst` user with
   sudo on SRV-WEB01. Copy your LOG01 SSH public key to SRV-WEB01 (`ssh-copy-id analyst@10.0.100.10`) while SSH is
   still open.
2. On LOG01 enable the TCP syslog receiver:

   ```bash
   sudo tee /etc/rsyslog.d/10-receiver.conf >/dev/null <<'EOF'
   module(load="imtcp")
   input(type="imtcp" port="514")
   template(name="PerHost" type="string" string="/var/log/remote/%HOSTNAME%.log")
   if $fromhost-ip != '127.0.0.1' then { action(type="omfile" dynaFile="PerHost") stop }
   EOF
   sudo systemctl restart rsyslog && ss -tln | grep ':514'
   ```

3. On SRV-WEB01: `sudo LOG01=10.0.100.50 bash build-web01.sh`. Read the script before running it and note which
   control belongs to which deployment type.
4. Remove the NAT adapter from SRV-WEB01.

**Task 3 — Inventory the deployments (1.2.a)**

Fill a table with one row per control: *control, deployment type (network / endpoint / application / log management
/ container), what it sees, what it cannot see, how you verified it*. Use:

```bash
sudo nft list ruleset                     # network control on the host
sudo auditctl -l                          # endpoint telemetry rules
sudo aa-status | head -5                  # MAC confinement profiles (endpoint)
sudo tail -3 /var/log/nginx/access.log    # application log
docker inspect web-ro --format '{{.Config.User}} ro={{.HostConfig.ReadonlyRootfs}} caps={{.HostConfig.CapDrop}}'
```

**Task 4 — Agent-style vs agentless (1.2.b)**

1. *Local, agent-style view* on SRV-WEB01: generate a web-root change and read the audit record —
   `sudo touch /var/www/html/test.html && sudo ausearch -k webroot_change -i | tail -5`. This is the depth an agent
   gives: user, process, file and syscall.
2. *Agentless view* from LOG01: `./agentless-check.sh analyst@10.0.100.10`. It needs only SSH and credentials and
   sees configuration and state at the moment it runs.
3. Log management: on LOG01 `sudo tail /var/log/remote/SRV-WEB01.log` — events arrive without any agent (syslog
   forwarding), but only what SRV-WEB01's rsyslog is configured to send.
4. Write three differences (depth, continuity, ability to act) and one gap each method has.

**Task 5 — Signature AV and its limit (1.2.c)**

1. Download the EICAR test file to SRV-WEB01 before removing the NAT adapter (or copy it via LOG01):
   `curl -sO https://secure.eicar.org/eicar.com.txt`.
2. `clamscan eicar.com.txt` → detected by signature.
3. Change one character so that it is **no longer the EICAR file**: `sed 's/FILE/FILX/' eicar.com.txt > variant.txt`
   then `clamscan variant.txt` → not detected. The content is harmless text either way; the point is that a hash or
   exact-pattern signature misses a one-byte change. Write which modern antimalware techniques would still flag a
   *real* repacked sample (behaviour, heuristics, ML, reputation).
4. Delete both files: `rm -f eicar.com.txt variant.txt`.

**Task 6 — Risk register (1.4.a–d) and cloud responsibility (1.2.f)**

1. Open `data/risk-register.csv`. For R01 and R02 underline the **asset, threat, vulnerability and exploit** columns
   and explain the difference in your own words.
2. Add two risks you found in Tasks 3–5 (for example "signature AV misses variants" or "logs only forwarded, not
   integrity-protected"), then run:

   ```bash
   python3 risk_register.py ../data/risk-register.csv
   ```

3. Apply controls from `build-web01.sh` and re-score residual risk, for example SSH keys + nftables rate limit for R02
   and unattended upgrades for R08:
   `python3 risk_register.py ../data/risk-register.csv --after R02:2:5 --after R08:1:4`.
4. Cloud: the owner considers moving the shop to (a) a cloud VM (IaaS), (b) a managed web-app platform (PaaS),
   (c) a hosted shop service (SaaS). For each, list which of your eight risks would become the provider's
   responsibility and which would stay with the owner (identities, data, configuration, logging always stay).

**Task 7 — Defense in depth (1.5)**

1. Draw the layers (policy, physical, perimeter, network, host, application, data) and place each control from
   Task 3 in a layer, with *prevent / detect / respond*.
2. Test independence: from LOG01, `curl -s -o /dev/null -w '%{http_code}\n' http://10.0.100.10/` (allowed) and from
   any other address try SSH (blocked by nftables). Then stop nftables (`sudo systemctl stop nftables`) and confirm
   SSH key-only authentication still blocks password guessing (`ssh -o PubkeyAuthentication=no analyst@10.0.100.10`
   fails if you set `PasswordAuthentication no`). Restart nftables.
3. Name at least two **missing layers** (for example: no DMZ segmentation, no WAF, no offline backup, no MFA for the
   admin) and add them to the risk register as treatments.

## 9. Verification

| Check | Expected |
|---|---|
| CIA exercise | ≥ 8/10 match the key; E04 lists C, I and A |
| `sudo nft list ruleset` | `policy drop` on input; SSH only from 10.0.100.50 and 10.0.99.0/24 |
| `sudo auditctl -l` | Two watches with keys `webroot_change` and `sudoers_change` |
| `ausearch -k webroot_change -i` | Record showing `touch`, the user and `/var/www/html/test.html` |
| `/var/log/remote/SRV-WEB01.log` on LOG01 | New lines appear within seconds of activity on SRV-WEB01 |
| `agentless-check.sh` | Prints kernel, updates, nftables policy `drop`, auditd `active`, ClamAV DB date, listeners |
| `clamscan eicar.com.txt` / `variant.txt` | `FOUND` / `OK` |
| `docker inspect web-ro ...` | Non-root user (UID 101), `ro=true`, `caps=[ALL]` dropped |
| `risk_register.py` | Exit 0; R02 at the top (score 20, HIGH) |

## 10. Expected Output

Real output of the risk register script:

```text
$ python3 risk_register.py ../data/risk-register.csv --after R02:2:5 --after R08:1:4
id   score band    CIA  treatment asset
R02     20 HIGH    CI   mitigate  SRV-WEB01 SSH   -> residual 10 MEDIUM
R01     16 HIGH    C    mitigate  SRV-WEB01 public site
R05     12 MEDIUM  CI   mitigate  Payroll SaaS
R08     12 MEDIUM  CIA  mitigate  SRV-WEB01 OS   -> residual 4 LOW
R03     10 MEDIUM  IA   mitigate  Customer database
R07      9 MEDIUM  CI   avoid     Legacy FTP file drop
R06      6 LOW     A    transfer  Shop website
R04      3 LOW     I    accept    Office printer

Heat map (rows = likelihood, columns = impact)
         1         2         3         4         5
  5      .         .         .         .         .
  4      .         .         .        R01       R02
  3     R04        .        R07     R05,R08      .
  2      .         .        R06        .        R03
  1      .         .         .         .         .
confidentiality  5 risks: R01, R02, R05, R07, R08
integrity        6 risks: R02, R03, R04, R05, R07, R08
availability     3 risks: R03, R06, R08
```

Representative output of the other checks (values differ in your lab):

```text
$ clamscan --no-summary eicar.com.txt variant.txt
eicar.com.txt: Win.Test.EICAR_HDB-1 FOUND
variant.txt: OK

$ ./agentless-check.sh analyst@10.0.100.10
host:            SRV-WEB01
kernel:          6.8.0-49-generic
pending updates: 0
nftables policy: policy drop
auditd:          active
clamav db age:   2026-12-28 06:12:44
listening:       0.0.0.0:22 0.0.0.0:80 0.0.0.0:8080 127.0.0.53%lo:53 [::]:22 [::]:80 [::]:8080
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause and fix |
|---|---|---|---|---|
| 1 | On SRV-WEB01 change the forward line to `*.* @10.0.100.50:514` (single `@`) | Nothing new in `/var/log/remote/` on LOG01 | `ss -tln` on LOG01 shows only TCP 514; `tcpdump -ni ens3 udp port 514` on LOG01 shows packets arriving | Single `@` = UDP, receiver listens on TCP. Use `@@` (TCP) or load `imudp`. Lesson: log management gaps are silent — monitor that each source keeps sending |
| 2 | Add `tcp dport 22 accept` *after* the `log ... drop` line, and remove LOG01 from the SSH set | `agentless-check.sh` hangs then fails | `sudo nft list ruleset` order; `journalctl -k | grep nft-drop` shows LOG01 dropped | nftables evaluates top-down; a rule after an unconditional drop never matches. Agentless tools depend on network reachability and credentials |
| 3 | `sudo systemctl stop clamav-freshclam` and leave it for a week | Scans still "pass" | `agentless-check.sh` shows an old DB date | Signature AV is only as current as its last update; monitor signature age |
| 4 | In the register set R04 impact to 4 and keep `accept` | Script exits 1: `accepting an impact-4 risk needs a risk owner sign-off` | Read the validation message | High-impact acceptance must be a documented business decision with an owner, not an analyst default |

## 12. Final Solution

- CIA key: [data/cia-answer-key.csv](data/cia-answer-key.csv).
- Control inventory (expected): nftables = network (host-level) prevent + log; ClamAV = endpoint, signature, prevent;
  auditd = endpoint detect (agent-style depth); AppArmor = endpoint MAC containment; nginx logs = application detect;
  rsyslog forwarding = agentless log management; `web-ro` container = non-root, read-only, no capabilities.
- Agent vs agentless: auditd shows user/process/syscall in real time; the SSH check shows state only when run, but
  needs nothing installed and works on appliances.
- Risk register: R02 (20) and R01 (16) first; R04 accepted with documentation; R06 transferred; R07 avoided.
- Missing layers: DMZ/segmentation, WAF, MFA for administration, offline/immutable backups, centralised SIEM
  correlation and alerting (forwarded logs are stored but nobody is alerted).

## 13. Lessons Learned

- One incident can break several CIA properties; classify each effect separately.
- Every deployment type has a blind spot; the inventory must say what each control does *not* see.
- Agentless is broad and cheap, agent-based is deep and can act; most SOCs need both.
- Signature AV is fast and precise for known samples and blind to trivial changes.
- A risk register is only useful if threat, vulnerability and exploit are separated and each risk has an owner and
  a treatment.
- Defense in depth is about *independent* layers: test that one layer still protects when another is down.

## 14. Cleanup and Reset

1. On SRV-WEB01: `docker rm -f web-ro`, `sudo rm /etc/audit/rules.d/lab0101.rules && sudo augenrules --load`,
   `sudo rm /etc/rsyslog.d/90-forward-log01.conf && sudo systemctl restart rsyslog`, `rm -f /var/www/html/test.html`.
2. On SRV-WEB01 also `sudo rm /etc/ssh/sshd_config.d/50-lab0101.conf && sudo systemctl reload ssh`.
3. On LOG01: `sudo rm /etc/rsyslog.d/10-receiver.conf && sudo systemctl restart rsyslog`, `sudo rm -rf /var/log/remote`.
4. Or simply revert both VMs to the checkpoint taken after OS installation.
5. Restore the data files: `git checkout -- data/`.
