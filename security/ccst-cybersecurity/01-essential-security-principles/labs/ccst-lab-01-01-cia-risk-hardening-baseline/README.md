# Lab 01-01 — Security Vocabulary, CIA and a First Hardening Baseline

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-01-01-cia-risk-hardening-baseline` |
| Track / Module | Security — CCST Cybersecurity — [01 Essential Security Principles](../../README.md) |
| Level | 1 Fundamentals — vocabulary, CIA and attack surface on one server |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | VirtualBox, Hyper-V, KVM, VMware Workstation (GNS3 optional) |
| Requirements | Ubuntu Server 24.04 (free), Kali Linux or Ubuntu with nmap (free), any hypervisor, a spreadsheet |
| Exam mapping | CCST Cybersecurity 100-160 — 1.1 |
| Validation status | Static review — not executed end to end; commands checked against Ubuntu 24.04 documentation |

## 1. Objective

- Distinguish **vulnerability, threat, exploit and risk** by filling a risk register for a real (lab) server.
- Identify the **attack vectors** that reach the server and score each risk with likelihood × impact.
- Map each risk to the **CIA** principle it harms.
- Measure the server's **attack surface** from a tester VM, apply a **hardening** baseline, and measure again.
- Explain where each control sits in a **defense-in-depth** model.
- Classify the likely **types of attackers** and their **reasons for attacks**, and sign a **code-of-ethics**
  based rules-of-engagement statement before testing.

## 2. Scenario

A five-person accounting office has one Ubuntu server, `SRV1`, that stores customer files. A friend of the owner
installed it "with everything enabled". You are the new part-time IT support technician. Before changing anything,
the owner wants a one-page risk register in plain language, then a hardened server and proof that the attack
surface really shrank.

> **Legal and ethics:** the scans in this lab target only `SRV1`, a VM you built, on an isolated internal network.
> Scanning systems you do not own or have no written permission to test can be illegal. Read and sign
> [configs/rules-of-engagement.md](configs/rules-of-engagement.md) first — this is the professional habit the
> **code of ethics** asks for: written authorisation and a defined scope before any test.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| SRV1 | Target server ("everything enabled") | Ubuntu Server 24.04 LTS, 2 vCPU, 2 GB RAM | 1 |
| TESTER | Analyst/tester VM | Kali Linux (rolling) or Ubuntu Desktop + `nmap` | 1 |
| LAB-NET | Isolated segment | VirtualBox *Internal Network* `labnet` / Hyper-V private switch | 1 |

All software is free. Install packages on SRV1 while it has a temporary NAT adapter, then remove that adapter so the
lab network is isolated.

## 4. Topology

```mermaid
flowchart LR
    T["TESTER (Kali)<br/>eth0 10.10.20.50/24"] -- "LAB-NET port2" --- SW["LAB-NET<br/>internal network<br/>10.10.20.0/24"]
    SW -- "LAB-NET port1" --- S["SRV1 (Ubuntu 24.04)<br/>eth0 10.10.20.10/24"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| SRV1 | eth0 | 10.10.20.10/24 | none (isolated) | Target server |
| TESTER | eth0 | 10.10.20.50/24 | none (isolated) | Tester VM; also acts as "management workstation" |

## 6. VLAN Table

Not applicable — one flat isolated virtual network; segmentation is covered in Module 02.

## 7. Configuration Files

- [scripts/attack-surface-report.sh](scripts/attack-surface-report.sh) — snapshot of listening ports, services,
  accounts, SSH settings, firewall and pending updates (run before and after hardening).
- [configs/risk-register-template.csv](configs/risk-register-template.csv) — risk register with one example row.
- [configs/rules-of-engagement.md](configs/rules-of-engagement.md) — scope and ethics statement to sign.

## 8. Implementation Steps

### Task 1 — Build the "everything enabled" server

1. Install Ubuntu Server 24.04 on SRV1 with the OpenSSH server option. Set the address with netplan:

   ```yaml
   # /etc/netplan/50-lab.yaml
   network:
     version: 2
     ethernets:
       eth0:
         addresses: [10.10.20.10/24]
   ```

   ```bash
   sudo netplan apply
   ```

   (Your NIC may be called `enp0s3`; use the name from `ip -br link`.)
2. Simulate a careless install (lab only):

   ```bash
   sudo apt update
   sudo apt install -y apache2 vsftpd telnetd cups avahi-daemon
   sudo adduser --gecos "" olduser          # type a lab password when prompted, e.g. a throwaway phrase
   ```

### Task 2 — Sign the rules of engagement

Fill in and sign `configs/rules-of-engagement.md`. Note in your notebook *why* each line exists (authorisation,
scope, do no harm).

### Task 3 — Measure the attack surface (before)

1. On SRV1: `sudo ./attack-surface-report.sh before`
2. On TESTER:

   ```bash
   sudo nmap -sS -sV -p- 10.10.20.10 -oN srv1-before.txt
   sudo nmap -sU --top-ports 50 10.10.20.10 -oN srv1-udp-before.txt
   ```

3. Count open TCP and UDP ports and list each service with its purpose for the business ("needed / not needed").

### Task 4 — Fill the risk register (deliverable D1)

For at least **six** rows in `risk-register-template.csv`, separate the columns carefully:

| Column | Rule |
|---|---|
| vulnerability | A weakness on SRV1 (e.g. Telnet sends passwords in cleartext; FTP enabled; `olduser` account unused) |
| threat_actor_or_event | Who/what could cause harm (script kiddie, ransomware group, insider, disk failure) |
| exploit_or_technique | How the weakness is used (sniffing Telnet, password guessing, public exploit) |
| attack_vector | Remote access, web, removable media, insider, physical… |
| cia_impact | C, I and/or A |
| risk_score | likelihood × impact (1–25); 1–5 Low, 6–12 Medium, 13–19 High, 20–25 Critical |

Add the **attacker type and reason** for at least three rows (e.g. "opportunistic criminal — money", "former
employee — revenge").

### Task 5 — Apply the hardening baseline

```bash
# Remove services the office does not need
sudo apt purge -y telnetd vsftpd cups avahi-daemon
# Remove the unused account
sudo deluser --remove-home olduser
# SSH: no root login, no passwords once your key works, limited tries
ssh-keygen -t ed25519            # on TESTER, then:  ssh-copy-id <admin>@10.10.20.10
sudo tee /etc/ssh/sshd_config.d/50-hardening.conf >/dev/null <<'CONF'
PermitRootLogin no
PasswordAuthentication no
MaxAuthTries 3
X11Forwarding no
CONF
sudo sshd -t && sudo systemctl reload ssh
# Host firewall: deny by default; SSH from TESTER only; web from the lab subnet
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow from 10.10.20.50 to any port 22 proto tcp
sudo ufw allow from 10.10.20.0/24 to any port 80 proto tcp
sudo ufw enable
# Patching
sudo apt install -y unattended-upgrades && sudo dpkg-reconfigure -plow unattended-upgrades
```

Record each change in a change log (date, change, reason, risk ID it reduces).

### Task 6 — Measure again (after) and map defense-in-depth

1. `sudo ./attack-surface-report.sh after` on SRV1 and repeat the two `nmap` scans as `srv1-after*.txt`.
2. Compare: `diff <(grep open srv1-before.txt) <(grep open srv1-after.txt)`.
3. Place each control in a layer: policy (rules of engagement), physical (none yet — note the gap), network
   (ufw), host (removed services, patching), application (SSH settings), data (note: backups and encryption are
   missing — add them as open risks).

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| Fewer listening services | `ss -tulpn` on SRV1 | Telnet (23), FTP (21), CUPS (631), Avahi (5353) are gone |
| Tester view | `nmap -sS -sV -p- 10.10.20.10` | Only 22/tcp and 80/tcp open |
| Firewall | `sudo ufw status verbose` | Default deny incoming; two allow rules |
| SSH policy | `sudo sshd -T \| grep -E 'permitrootlogin\|passwordauthentication'` | `no` / `no` |
| Password login refused | `ssh -o PubkeyAuthentication=no <admin>@10.10.20.10` from TESTER | `Permission denied (publickey)` |
| Risk register | Open D1 | ≥ 6 rows, every row has distinct vulnerability/threat/exploit, CIA and a score |

## 10. Expected Output

Representative `nmap` summary before hardening:

```text
PORT    STATE SERVICE VERSION
21/tcp  open  ftp     vsftpd 3.0.5
22/tcp  open  ssh     OpenSSH 9.6p1 Ubuntu 3ubuntu13 (Ubuntu Linux; protocol 2.0)
23/tcp  open  telnet  Linux telnetd
80/tcp  open  http    Apache httpd 2.4.58 ((Ubuntu))
631/tcp open  ipp     CUPS 2.4
```

After hardening:

```text
PORT   STATE    SERVICE VERSION
22/tcp open     ssh     OpenSSH 9.6p1 Ubuntu 3ubuntu13 (Ubuntu Linux; protocol 2.0)
80/tcp open     http    Apache httpd 2.4.58 ((Ubuntu))
Not shown: 65533 filtered tcp ports (no-response)
```

`ufw status verbose`:

```text
Status: active
Default: deny (incoming), allow (outgoing), disabled (routed)
To                         Action      From
--                         ------      ----
22/tcp                     ALLOW IN    10.10.20.50
80/tcp                     ALLOW IN    10.10.20.0/24
```

Versions will differ with the patch level of your image.

## 11. Troubleshooting Scenarios

**Fault 1 — Locked out of SSH after hardening.** Break it: set `PasswordAuthentication no` before copying your
key. Symptom: `Permission denied (publickey)`. Diagnose: VM console, `sudo sshd -T | grep passwordauth`,
`ls ~/.ssh/authorized_keys`. Root cause: no authorised key. Fix: from the console temporarily allow passwords,
run `ssh-copy-id`, disable passwords again. Lesson: always keep a second access path (console) when hardening.

**Fault 2 — nmap shows every port "filtered", even 22.** Break it: `sudo ufw allow from 10.10.20.5 …` (wrong
source). Symptom: TESTER times out. Diagnose: `sudo ufw status numbered`, `sudo journalctl -k | grep UFW`. Root
cause: rule source address does not match TESTER. Fix: `sudo ufw delete <n>` and add the correct rule.

**Fault 3 — A risk row mixes up terms.** Example: vulnerability = "hackers". Diagnose: ask "is this a weakness of
*our* system?" Fix: hackers is the threat actor; the vulnerability is, for example, "Telnet sends credentials in
cleartext".

## 12. Final Solution

SRV1 exposes only SSH (key-only, from TESTER) and HTTP (lab subnet), runs automatic security updates, and has no
unused accounts or legacy cleartext services. The risk register (D1) lists at least six risks with clearly
separated vulnerability/threat/exploit, attack vector, CIA impact, score and owner, and marks backups and data
encryption as open risks for later modules. The signed rules of engagement document the ethical scope. Reference
files: [scripts/attack-surface-report.sh](scripts/attack-surface-report.sh),
[configs/risk-register-template.csv](configs/risk-register-template.csv).

## 13. Lessons Learned

- A vulnerability is *our* weakness, a threat is *who/what* may harm us, an exploit is *how*, and risk is
  *how likely × how bad*.
- Every service you remove eliminates its vulnerabilities forever; patching only fixes known ones.
- Hardening one host is one layer; defense-in-depth needs physical, network, data and policy layers too.
- Measure before and after: an outside scan is the evidence an auditor (or owner) trusts.
- Ethical practice starts before the first command: written scope and authorisation.

## 14. Cleanup and Reset

- Revert both VMs to the snapshot taken before Task 1, or delete them.
- If you keep SRV1 for later labs, leave the hardening in place and delete the `srv1-*.txt` scan files and the
  `attack-surface-*.txt` reports, which describe your lab host.
- Remove the temporary NAT adapter if you added one; keep the lab network isolated.
