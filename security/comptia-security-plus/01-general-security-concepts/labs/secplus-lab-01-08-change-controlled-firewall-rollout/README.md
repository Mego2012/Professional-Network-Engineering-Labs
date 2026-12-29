# Lab 01-08 — Change-Controlled Firewall Rollout: Dependencies, Allow/Deny Lists, Restarts, Legacy Apps and Automatic Backout

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-01-08-change-controlled-firewall-rollout` |
| Track / Module | Security — CompTIA Security+ — [01 General Security Concepts](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation, physical lab hosts; optional GNS3 for the server network |
| Requirements | Ubuntu Server 24.04 LTS VMs (free) with nftables and conntrack; Git; Python 3.10+ with PyYAML; lab 01-04 directory (its `change_check.py`) |
| Exam mapping | CompTIA Security+ SY0-801 — 1.2 (1.2.a, 1.2.b, 1.2.c, 1.2.d) |
| Validation status | `flow_gap.py`, `nft -c` on all three rulesets, lab 01-04's `change_check.py` on `rfc-0533.yaml`, and `apply_with_rollback.sh` (inside an isolated network namespace, both the rollback and the confirm path) were executed while writing the lab; that output is real. The multi-VM deployment and application symptoms are representative |

## 1. Objective

- Turn a security improvement (default-deny host firewall) into a controlled change: impact analysis from real
  flow data, **stakeholders** for every dependency, **test results** from staging, a **backout plan** that runs by
  itself, and a **maintenance window** (1.2.a).
- Discover **dependencies** before the change, design **allow lists** and a **deny list**, and plan **service
  and application restarts** and the resulting **downtime**, including a **legacy application** (1.2.b).
- Recognise **restricted activities** (flushing a production firewall, editing outside the window) and handle
  them with approvals and automation (1.2.b).
- Update the **diagram** and the **server firewall standard/runbook** in the same change, tracked in **version
  control** (1.2.c, 1.2.d).

## 2. Scenario

APP01 runs a legacy Java 8 billing application. A penetration test showed that APP01 accepts and initiates any
connection, which made lateral movement trivial. The security team drafted `configs/app01-proposed.nft`
(default deny in both directions). The billing owner fears month-end failures. You must prove which flows the
draft would break, fix the ruleset, write the RFC, and deploy it with an automatic rollback so that a mistake
cannot lock out the administrators or stop billing for more than minutes.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| APP01 | Ubuntu Server 24.04 VM | Legacy billing app host 10.0.100.70 (target of the change) | Yes |
| APP-STG01 | Clone of APP01 | Staging copy for the test results | Yes |
| ADMIN01 | Any OS with Git and Python 3 | Repository, flow analysis, RFC lint 10.0.99.10 | Yes |
| Dependency hosts | One small Linux VM can host several addresses | DB 10.0.100.90, DNS 10.0.100.53, NTP 10.0.100.123, LDAP 10.0.100.11, NFS 10.0.100.95, syslog 10.0.100.60, monitoring 10.0.100.80 | Yes |

## 4. Topology

```mermaid
flowchart LR
    U["Users 10.0.10.0/24<br/>(10.0.10.66 quarantined)"] -- "tcp/443" --> A["APP01 10.0.100.70<br/>nftables default deny"]
    M["ADMIN01 10.0.99.10"] -- "tcp/22" --> A
    P["Prometheus 10.0.100.80"] -- "tcp/9100" --> A
    DB["PostgreSQL 10.0.100.90"] -- "tcp/8009 AJP callback" --> A
    A -- "tcp/5432" --> DB
    A -- "udp+tcp/53" --> DNS["DNS 10.0.100.53"]
    A -- "udp/123" --> NTP["NTP 10.0.100.123"]
    A -- "tcp/389 StartTLS" --> DC["LDAP 10.0.100.11"]
    A -- "tcp/2049 (month-end)" --> NFS["NFS 10.0.100.95"]
    A -- "tcp/514" --> LOG["Syslog 10.0.100.60"]
```

## 5. IP Addressing Table

| Host | Address | Service used by / from APP01 |
|---|---|---|
| APP01 | 10.0.100.70/24 | — |
| Users | 10.0.10.0/24 | HTTPS in |
| ADMIN01 | 10.0.99.10 | SSH in |
| Prometheus | 10.0.100.80 | tcp/9100 in |
| PostgreSQL | 10.0.100.90 | tcp/5432 out, tcp/8009 in (AJP callback) |
| DNS | 10.0.100.53 | udp/tcp 53 out |
| NTP | 10.0.100.123 | udp/123 out |
| LDAP (DC) | 10.0.100.11 | tcp/389 out |
| NFS | 10.0.100.95 | tcp/2049 out (month-end only) |
| Syslog | 10.0.100.60 | tcp/514 out |

## 6. VLAN Table

Not applicable — the lab uses one server network 10.0.100.0/24 plus the user and management networks; give a single
dependency VM several secondary addresses if you are short of resources.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/app01-current.nft](configs/app01-current.nft) | As-found accept-all policy |
| [configs/app01-proposed.nft](configs/app01-proposed.nft) | Draft default-deny ruleset (gaps) |
| [configs/app01-final.nft](configs/app01-final.nft) | Reference ruleset after the review |
| [data/observed-flows.csv](data/observed-flows.csv) | Seven days of conntrack flows, summarised |
| [scripts/flow_gap.py](scripts/flow_gap.py) | Observed flows vs allow list: MISSING / ALLOWED / UNUSED |
| [scripts/apply_with_rollback.sh](scripts/apply_with_rollback.sh) | Syntax check, backup, apply, confirm-or-rollback |
| [data/rfc-0533.yaml](data/rfc-0533.yaml) | Reference change request |

## 8. Implementation Steps

**Task 1 — Collect dependencies (impact analysis).** On APP01 (or use the provided CSV):

```bash
sudo apt install -y conntrack
sudo conntrack -L -o extended 2>/dev/null | awk '{print $3, $6, $7, $8}' | sort | uniq -c | sort -rn | head -30
sudo ss -tnp state established
```

Seven days is the minimum observation period in this scenario — the NFS export runs only at month-end (7 flows).
Ask the service owner about yearly or quarterly jobs as well: flow data alone never proves completeness.

**Task 2 — Test the draft against the evidence.**

```bash
python3 scripts/flow_gap.py data/observed-flows.csv configs/app01-proposed.nft
```

For each MISSING line name the **stakeholder** who would have noticed the outage and *when* (monitoring at once,
logins next morning, finance at month-end, the SOC never — logs would just stop).

**Task 3 — Fix the ruleset.** Add allow-list entries for each legitimate dependency, add TCP/53 (DNS falls back to
TCP for large answers even if not observed), and add a **deny list** set `quarantine` that drops the compromised
workstation 10.0.10.66 *before* the users' allow rule (on a default-deny host a deny list overrides allows; on a
default-allow device it would be the only control). Check:

```bash
nft -c -f my-app01.nft && python3 scripts/flow_gap.py data/observed-flows.csv my-app01.nft
```

Discuss the UNUSED TCP/53 rule: keep it with a justification, or remove it? Who decides?

**Task 4 — Legacy application and restarts.** The billing app caches failed LDAP connections and keeps an AJP
listener for callbacks from the DB host. Decide: the firewall change itself needs no service restart, but the
application must be restarted if it was started while LDAP was blocked (in staging), and the AJP callback must be
restricted to 10.0.100.90 only. Record expected downtime (application restart ≈ 3–5 minutes) and the legacy
mitigation in the RFC.

**Task 5 — RFC and lint.** Write the RFC (compare with `data/rfc-0533.yaml`) and lint it with lab 01-04's tool:

```bash
python3 ../secplus-lab-01-04-change-management-basics/scripts/change_check.py data/rfc-0533.yaml
```

Flushing a production ruleset is a **restricted activity** in the change policy: it is allowed only inside the
approved window, by the named implementer, through the reviewed script.

**Task 6 — Version control and documentation.** Commit `app01-final.nft`, the updated Mermaid diagram (section 4
of this lab is the target diagram) and the runbook text in one branch `rfc-0533`; tag the merge `rfc-0533`.

**Task 7 — Staging test and deployment with automatic backout.**

```bash
sudo bash scripts/apply_with_rollback.sh configs/app01-final.nft 180
# from a SECOND SSH session within 180 s, after the smoke tests:
sudo touch /run/nft-confirm
sudo systemctl restart legacy-billing        # application restart from the plan
```

First practise the failure path in staging: run it without confirming and watch the automatic rollback.

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | `flow_gap.py` reports 0 missing flows for your ruleset | Exit code 0 |
| 2 | `nft -c` accepts the ruleset; the RFC lint says READY | Commands above |
| 3 | Unconfirmed apply rolls back automatically; confirmed apply stays | `journalctl -t rfc-change` |
| 4 | From 10.0.10.66 HTTPS is dropped (counter on the quarantine rule increases); from 10.0.10.50 it works | `nft list set inet filter quarantine`, `nft list chain inet filter input` counters |
| 5 | After the change: login (LDAP), DB queries, a test NFS mount, syslog arrival, Prometheus target UP | Smoke tests |
| 6 | Nothing listed as a dependency appears in `app01-*-drop` log lines for 30 minutes | `journalctl -k \| grep app01-` |

## 10. Expected Output

Real output — the draft:

```text
$ python3 scripts/flow_gap.py data/observed-flows.csv configs/app01-proposed.nft
ALLOWED  in  tcp 10.0.10.0/24      443    48211 flows  nginx
ALLOWED  in  tcp 10.0.99.10         22      312 flows  sshd
MISSING  in  tcp 10.0.100.80      9100    20160 flows  node_exporter
ALLOWED  out tcp 10.0.100.90      5432    96002 flows  java(legacy-billing)
ALLOWED  out udp 10.0.100.53        53   150331 flows  systemd-resolved
MISSING  out tcp 10.0.100.11       389     4410 flows  java(legacy-billing)
ALLOWED  out udp 10.0.100.123      123     1008 flows  chronyd
MISSING  out tcp 10.0.100.95      2049        7 flows  mount.nfs(month-end export)
MISSING  out tcp 10.0.100.60       514    30211 flows  rsyslogd
MISSING  in  tcp 10.0.100.90      8009       12 flows  java(legacy-billing AJP callback)

5 observed flow(s) would be dropped; 0 rule(s) matched no observed flow
```

Real output — the final ruleset:

```text
$ python3 scripts/flow_gap.py data/observed-flows.csv configs/app01-final.nft
ALLOWED  in  tcp 10.0.10.0/24      443    48211 flows  nginx
ALLOWED  in  tcp 10.0.99.10         22      312 flows  sshd
ALLOWED  in  tcp 10.0.100.80      9100    20160 flows  node_exporter
ALLOWED  out tcp 10.0.100.90      5432    96002 flows  java(legacy-billing)
ALLOWED  out udp 10.0.100.53        53   150331 flows  systemd-resolved
ALLOWED  out tcp 10.0.100.11       389     4410 flows  java(legacy-billing)
ALLOWED  out udp 10.0.100.123      123     1008 flows  chronyd
ALLOWED  out tcp 10.0.100.95      2049        7 flows  mount.nfs(month-end export)
ALLOWED  out tcp 10.0.100.60       514    30211 flows  rsyslogd
ALLOWED  in  tcp 10.0.100.90      8009       12 flows  java(legacy-billing AJP callback)
UNUSED   ip daddr 10.0.100.53 tcp dport 53 accept comment "DNS (large answers)"

0 observed flow(s) would be dropped; 1 rule(s) matched no observed flow

$ python3 ../secplus-lab-01-04-change-management-basics/scripts/change_check.py data/rfc-0533.yaml
RFC-0533  Default-deny host firewall on APP01 (legacy billing)  [normal]
  => READY: 0 blocking, 0 warning(s)
```

Real output of `apply_with_rollback.sh` (run in an isolated network namespace while writing the lab):

```text
Applied. From a NEW SSH session run:  sudo touch /run/nft-confirm   (within 3s)
No confirmation - rolled back to /var/backups/nft-pre-20261229-224803.nft
rc=1
Applied. From a NEW SSH session run:  sudo touch /run/nft-confirm   (within 5s)
Confirmed - keeping the new ruleset. Backup: /var/backups/nft-pre-20261229-224806.nft
rc=0
```

Representative kernel log for a dependency that was missed:

```text
kernel: app01-out-drop IN= OUT=eth0 SRC=10.0.100.70 DST=10.0.100.95 LEN=60 ... PROTO=TCP SPT=917 DPT=2049 SYN
```

## 11. Troubleshooting Scenarios

| # | Inject (staging) | Symptom |
|---|---|---|
| F1 | Deploy `app01-proposed.nft` and wait for the month-end job | Billing UI works; the finance export fails days later |
| F2 | Put the quarantine rule **after** `ip saddr 10.0.10.0/24 tcp dport 443 accept` | 10.0.10.66 still reaches the app |
| F3 | Apply the final ruleset but skip the application restart in staging (LDAP had been blocked earlier) | Users get "directory unavailable" although LDAP is allowed now |
| F4 | Run `nft flush ruleset` by hand during business hours "to test something" | Monitoring alarms; audit finds no RFC |
| F5 | Remove `ct state established,related accept` from the output chain | Inbound HTTPS sessions hang after the handshake |

<details><summary>Answer key</summary>

| # | Root cause | Fix and lesson |
|---|---|---|
| F1 | Rare dependency (NFS, tcp/2049) not in the allow list | Observe long enough, ask the owner about periodic jobs, test the month-end job in staging |
| F2 | First match wins; the allow rule accepted the host before the deny list | Deny-list (override) rules go before broader allows |
| F3 | Legacy app caches the failed state; dependency restored but the app still failing | Application restart is part of the plan; legacy behaviour documented in the RFC |
| F4 | Restricted activity outside change control | Only the reviewed script in an approved window; alert on ruleset changes (`nft monitor`, auditd on `/usr/sbin/nft`) |
| F5 | Replies to permitted inbound connections are dropped by the default-deny output policy | Keep the stateful return rule in both chains |

</details>

## 12. Final Solution

[configs/app01-final.nft](configs/app01-final.nft) deployed with
[scripts/apply_with_rollback.sh](scripts/apply_with_rollback.sh) inside the window of
[data/rfc-0533.yaml](data/rfc-0533.yaml); `flow_gap.py` reports no missing flows; the legacy application was
restarted as planned; diagram, SEC-STD-04 and runbook RB-APP01 were updated in the same tagged commit.

## 13. Lessons Learned

- Default-deny is the right end state, but the change is only safe with evidence of every dependency.
- Allow lists define what is permitted; deny lists override; rule order decides which wins.
- Backout must work when you have lost access — automatic rollback ("commit confirmed") is that plan.
- Legacy applications add hidden restarts and protocols; document them as risk, not as surprises.

## 14. Cleanup and Reset

```bash
sudo nft -f configs/app01-current.nft        # restore the as-found policy (or revert the VM snapshot)
sudo rm -f /var/backups/nft-pre-*.nft /run/nft-confirm
```

Delete the `rfc-0533` branch and tag from your lab repository if you want to repeat the exercise, and remove secondary
addresses from the dependency VM.
