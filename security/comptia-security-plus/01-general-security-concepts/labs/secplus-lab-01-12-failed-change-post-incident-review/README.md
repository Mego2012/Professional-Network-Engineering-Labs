# Lab 01-12 — Failed Change Post-Incident Review: TLS Hardening Outage, Fail Forward Gone Wrong and the Corrective Change

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-01-12-failed-change-post-incident-review` |
| Track / Module | Security — CompTIA Security+ — [01 General Security Concepts](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation or physical lab hosts |
| Requirements | Python 3.10+ with PyYAML; HAProxy 2.8 (free, `apt install haproxy`) for config checks; optional Ubuntu VM to replay the configs; lab 01-04 directory (`change_check.py`) |
| Exam mapping | CompTIA Security+ SY0-801 — 1.2 (1.2.a, 1.2.b, 1.2.c, 1.2.d) |
| Validation status | `timeline.py`, lab 01-04's `change_check.py` on both RFCs, and `haproxy -c` (HAProxy 2.8.30, certificate paths replaced by a lab certificate) on all three configurations were executed while writing the lab; that output is real. The incident logs are synthetic; replaying the outage on VMs is static review |

## 1. Objective

- Reconstruct an incident caused by a security change from four evidence sources (change tool, load balancer,
  monitoring, Git history) into one timeline.
- Identify every failure of the **change process**: misuse of the emergency path, self-approval instead of
  **CAB** review, missing **stakeholders**, no **impact analysis**, unrepresentative **test results**, untested
  **backout plan**, an unapproved **fail forward**, no **maintenance window** (1.2.a).
- Explain the **technical implications** that were missed: **legacy application** protocol limits,
  **dependencies** (monitoring probe), **service restart** vs reload, **downtime**, and an **allow list** turned
  into "any" (1.2.b).
- Find where **documentation** and **version control** were bypassed and how Git evidence shows it (1.2.c, 1.2.d).
- Write a blameless post-incident review (PIR) and a corrective RFC that passes review.

## 2. Scenario

On Tuesday 2027-01-19 at 17:21 an engineer created RFC-0611 to remove TLS 1.0/1.1 from the edge load balancer
LB01 after an external scan finding. It was marked *emergency* and self-approved. Within two minutes of the
HAProxy restart, card payments in all 40 stores failed (terminals only speak TLS 1.0). A cipher "fix" did not
help; at 19:04 a hotfix re-enabled TLS 1.0 and bound the payment listener to `0.0.0.0`, which restored payments
and exposed the settlement API to the Internet — a request from 198.51.100.77 succeeded two minutes later. A
second engineer reverted it at 21:28. You lead the post-incident review.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| PIR01 | Any OS with Python 3 + PyYAML and HAProxy | Evidence analysis, config checks | Yes |
| LB01 (optional) | Ubuntu Server 24.04 VM with HAProxy 2.8 | Replays the three configurations | Yes |
| TERM01 (optional) | Linux VM with `openssl s_client` | Simulates a TLS 1.0-only terminal (`-tls1`, OpenSSL `@SECLEVEL=0`) | Yes |

## 4. Topology

```mermaid
flowchart LR
    T["Store terminals<br/>10.20.5.0/24<br/>Java 7, TLS 1.0 only"] -- "WAN" --> P["fe_pay 10.0.100.10:8443"]
    I["Internet<br/>198.51.100.77"] -. "reached fe_pay after 19:04 hotfix (bind 0.0.0.0)" .-> P
    M["Monitoring probe<br/>10.0.99.40"] --> MON["fe_mon 10.0.99.10:8443"]
    U["Customers"] --> W["fe_www 203.0.113.10:443"]
    subgraph LB01["LB01 HAProxy"]
      P
      MON
      W
    end
    P --> PAY["pay1 10.0.100.31:8080"]
    W --> WEB["web1/web2 10.0.100.21-22"]
    MON --> WEB
```

## 5. IP Addressing Table

| Element | Address | Notes |
|---|---|---|
| fe_www | 203.0.113.10:443 | Public website (RFC 5737 address) |
| fe_pay | 10.0.100.10:8443 | Store settlement API (internal) |
| fe_pay_legacy (final) | 10.0.100.11:8443 | Time-limited TLS 1.0 exception, stores only |
| fe_mon | 10.0.99.10:8443 | Monitoring probe target |
| Store terminals | 10.20.5.0/24 | 40 stores |
| Monitoring probe | 10.0.99.40 | Old OpenSSL, RSA-only ciphers |
| pay1 / web1 / web2 | 10.0.100.31 / .21 / .22 | Back ends |

## 6. VLAN Table

Not applicable — the lab is an evidence review; the optional replay uses one host-only network with secondary
addresses on LB01.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/rfc-0611.yaml](data/rfc-0611.yaml) | The change as recorded |
| [data/logs/](data/logs/change-tool.log) | `change-tool.log`, `lb01-haproxy.log`, `monitoring.log`, `git-reflog.txt` |
| [configs/haproxy-rfc0611.conf](configs/haproxy-rfc0611.conf) | Configuration after RFC-0611 (outage) |
| [configs/haproxy-hotfix.conf](configs/haproxy-hotfix.conf) | Configuration after the 19:04 hotfix (exposure) |
| [configs/haproxy-final.conf](configs/haproxy-final.conf) | Corrected configuration (RFC-0614) |
| [scripts/timeline.py](scripts/timeline.py) | Merges the logs into one timeline |
| [data/rfc-0614.yaml](data/rfc-0614.yaml) | Reference corrective RFC |

## 8. Implementation Steps

**Task 1 — Build the timeline.**

```bash
python3 scripts/timeline.py data/logs
```

Mark the phases: change creation/approval, implementation, detection, diagnosis, failed fix, fail forward,
secondary security event, recovery, review. How long from first failure to the sev1 ticket? Why did the
monitoring alert (17:33) not trigger a rollback?

**Task 2 — Lint the recorded RFC and go beyond the linter.**

```bash
python3 ../secplus-lab-01-04-change-management-basics/scripts/change_check.py data/rfc-0611.yaml
```

The linter finds only 2 blocking items because the emergency type skips the CAB and window checks. List what a
human reviewer sees in addition: was this really an emergency (a scan finding is not an active outage)? Who
approved? "Users affected: 0" for a payment front end? Test on a laptop? Backout "restore .bak" never tested and
no trigger? `restart` at 17:30 on a business day?

**Task 3 — Diff the configurations.**

```bash
diff configs/haproxy-rfc0611.conf configs/haproxy-hotfix.conf
diff configs/haproxy-rfc0611.conf configs/haproxy-final.conf
sudo haproxy -c -f configs/haproxy-final.conf      # on LB01 with real certificate paths
```

Explain technically: `ssl-min-ver TLSv1.2` in `global` applies to **every** bind, including fe_pay (legacy
terminals) and fe_mon (old probe: `no shared cipher` because only ECDSA suites were left and the probe is
RSA-only). The hotfix's `bind 0.0.0.0:8443 ... ciphers ALL` both lowered the protocol and widened the listener to
every address of LB01, including the public one — an allow list (listener address) became "any".

**Task 4 — Version control evidence.** From `data/logs/git-reflog.txt`: which commits went to `main` without a
merge request (no "Merge pull request")? Which commit messages reference no RFC? In a real repository use
`git log --first-parent --no-merges main` and require protected branches and signed commits.

**Task 5 — Decide: backout or fail forward?** At 17:40 the backout plan (restore the previous file) would have
taken about one minute. Write the decision rule that should have applied (trigger: payment error rate > 2 % for
5 minutes → roll back, no further attempts). When is fail forward acceptable? (Only with an approved, tested fix
and a time box — not as an improvised config edit.)

**Task 6 — Write the PIR (blameless).** Sections: summary, impact (minutes, stores, security exposure), timeline,
root causes (process and technical), what went well, corrective actions with owners and dates. Include the
security event: the Internet-exposed settlement API must be investigated (who was 198.51.100.77, what was
settled?) as a separate incident.

**Task 7 — Corrective change.** Write RFC-0614 and lint it (compare with `data/rfc-0614.yaml`); the configuration
is `configs/haproxy-final.conf`: TLS 1.2 floor everywhere, a separate legacy listener restricted to the store
network with a documented, expiring risk exception (a **compensating control**), probe upgraded, reload instead
of restart.

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Timeline with phases; impact 239 minutes; detection-to-ticket 37 minutes | `timeline.py` |
| 2 | At least eight process failures listed, each mapped to a 1.2.a/b/c/d element | PIR |
| 3 | Technical root causes: global TLS floor hits legacy terminals and probe; hotfix widened listener and protocol | Task 3 |
| 4 | Unreviewed commits identified (1f2a9b7, 4e88c0d, 7b3d5f1) | Task 4 |
| 5 | `change_check.py data/rfc-0614.yaml` (or yours) → READY; `haproxy -c` valid | Section 10 |
| 6 | Corrective actions include procedure changes (emergency criteria, no self-approval, protected branch, rollback triggers) | PIR |

## 10. Expected Output

Real output:

```text
$ python3 scripts/timeline.py data/logs
12-02 10:11:09 -69551m  git-reflog     a6c4410  m.alvarez Merge pull request 41: renew www certificate
01-19 17:21:40    +0m  change-tool    RFC-0611 created by k.ito type=emergency
01-19 17:22:05    +0m  change-tool    RFC-0611 approved by k.ito (self-approval permitted for emergency type)
01-19 17:28:31    +6m  git-reflog     1f2a9b7  k.ito TLS hardening (RFC-0611)
01-19 17:31:02    +9m  lb01-haproxy   LB01 systemd: Stopping HAProxy Load Balancer...
01-19 17:31:03    +9m  lb01-haproxy   LB01 systemd: Started HAProxy Load Balancer.
01-19 17:31:40   +10m  lb01-haproxy   LB01 haproxy[2210]: 10.20.5.17:40112 [19/Jan/2027:17:31:40] fe_pay/1: SSL handshake failure (unsupported proto
01-19 17:32:10   +10m  lb01-haproxy   LB01 haproxy[2210]: 10.20.5.18:51544 [19/Jan/2027:17:32:10] fe_pay/1: SSL handshake failure (unsupported proto
01-19 17:33:00   +11m  monitoring     ALERT pay-gateway-settlement error rate 100% (store terminals 10.20.5.0/24)
01-19 17:58:44   +37m  lb01-haproxy   LB01 haproxy[2210]: 10.0.99.40:33012 [19/Jan/2027:17:58:44] fe_mon/1: SSL handshake failure (no shared cipher)
01-19 17:59:30   +37m  monitoring     ALERT synthetic-check www TLS probe failed (monitoring probe 10.0.99.40)
01-19 18:10:00   +48m  monitoring     TICKET INC-7781 stores report card payments failing (sev1)
01-19 18:39:02   +77m  git-reflog     4e88c0d  k.ito fix ciphers
01-19 18:40:12   +78m  lb01-haproxy   LB01 systemd: Stopping HAProxy Load Balancer...
01-19 18:40:13   +78m  lb01-haproxy   LB01 systemd: Started HAProxy Load Balancer.
01-19 18:41:00   +79m  lb01-haproxy   LB01 haproxy[2390]: 10.20.5.17:40190 [19/Jan/2027:18:41:00] fe_pay/1: SSL handshake failure (unsupported proto
01-19 19:04:40  +103m  git-reflog     7b3d5f1  k.ito hotfix: allow TLSv1 on fe_pay again + bind 0.0.0.0 temporary
01-19 19:05:31  +103m  lb01-haproxy   LB01 systemd: Stopping HAProxy Load Balancer...
01-19 19:05:32  +103m  lb01-haproxy   LB01 systemd: Started HAProxy Load Balancer.
01-19 19:06:02  +104m  lb01-haproxy   LB01 haproxy[2511]: 198.51.100.77:61001 [19/Jan/2027:19:06:02] fe_pay/1: 200 POST /api/v1/settle (TLSv1)
01-19 19:07:00  +105m  monitoring     RESOLVED pay-gateway-settlement error rate 0%
01-19 19:12:00  +110m  monitoring     ALERT edge-firewall new source country for fe_pay 198.51.100.77
01-19 21:02:11  +220m  change-tool    RFC-0611 comment by m.alvarez: "please add payment gateway to stakeholders?"
01-19 21:28:55  +247m  git-reflog     c91e0a2  m.alvarez Revert fe_pay hotfix; tls 1.2 floor everywhere; separate fe_pay_legacy listener for 10.20.5
01-19 21:30:10  +248m  lb01-haproxy   LB01 systemd: Stopping HAProxy Load Balancer...
01-19 21:30:11  +248m  lb01-haproxy   LB01 systemd: Started HAProxy Load Balancer.
01-19 21:31:00  +249m  monitoring     RESOLVED synthetic-check www TLS probe ok
01-20 09:15:00  +953m  change-tool    RFC-0611 ECAB retrospective review scheduled for 2027-01-21

First failure 17:31, last RESOLVED 21:31 -> 239 minutes of impact

$ python3 ../secplus-lab-01-04-change-management-basics/scripts/change_check.py data/rfc-0611.yaml
RFC-0611  TLS hardening on the edge load balancer LB01 (disable TLS 1.0/1.1, weak ciphers)  [emergency]
  WARN  owner should be a named person, not a team
  WARN  no business/service-owner stakeholder listed
  WARN  backout plan has no decision trigger (when do we roll back?)
  WARN  backout plan not tested
  WARN  emergency change: schedule the retrospective ECAB review
  BLOCK a service restart causes downtime but expected_downtime_min is 0
  WARN  no dependencies listed (DNS, auth, database, upstream apps?)
  WARN  documentation.diagrams_updated not set
  WARN  documentation.policies_procedures_updated not set
  BLOCK documentation.version_control_ref not set
  => NOT READY: 2 blocking, 8 warning(s)

$ python3 ../secplus-lab-01-04-change-management-basics/scripts/change_check.py data/rfc-0614.yaml
RFC-0614  TLS 1.2 floor on LB01 with an isolated, time-limited legacy listener for store terminals  [normal]
  => READY: 0 blocking, 0 warning(s)

$ for f in configs/haproxy-*.conf; do haproxy -c -f "$f"; done     # certificate paths replaced by a lab cert
haproxy-final.conf: Configuration file is valid
haproxy-hotfix.conf: Configuration file is valid
haproxy-rfc0611.conf: Configuration file is valid
```

All three configurations are *syntactically* valid — `haproxy -c` cannot tell you that a change breaks a legacy
client or exposes a listener. That is what impact analysis and review are for.

## 11. Troubleshooting Scenarios

Each finding below is a fault in process or configuration; decide the root cause before opening the key.

| # | Evidence | Question |
|---|---|---|
| F1 | `type=emergency`, approved 25 s after creation by the creator | What was wrong with the approval process? |
| F2 | `stakeholders: [Infra team, Security]`, `dependencies: []` | Who should have been asked, and what would they have said? |
| F3 | `test_results.environment: lab laptop` | Why did the test pass? |
| F4 | fe_mon `no shared cipher` at 17:58 | Which dependency broke and why? |
| F5 | Restart at 18:40 and 19:05 without new RFC | What happened to change control during the incident? |
| F6 | 19:06 `198.51.100.77 ... 200 POST /api/v1/settle (TLSv1)` | Why could an Internet host reach the payment API? |
| F7 | `diagrams_updated: false`, no version_control_ref | Why does this matter for the next engineer? |

<details><summary>Answer key</summary>

| # | Root cause | Corrective action |
|---|---|---|
| F1 | Emergency path misused for a planned risk reduction; self-approval removed separation of duties | Emergency criteria (active outage/active attack only); emergency changes need an ECAB member's approval |
| F2 | Impact analysis skipped the business owner of payments and the monitoring team; legacy terminals unknown | Dependency map in the CMDB; mandatory service-owner stakeholder |
| F3 | Test environment had no legacy client — results not representative | Staging with a real terminal or a TLS 1.0 client simulation |
| F4 | Probe supports only RSA key exchange/ciphers; new cipher list had only ECDSA suites | Inventory client capabilities; upgrade probe first |
| F5 | Changes during the incident made outside change control (no review, restarts not reloads) | Incident change procedure: incident commander approves, every change logged, backout before new fixes |
| F6 | Hotfix bound fe_pay to `0.0.0.0` (all addresses incl. public) and allowed `ciphers ALL` | Never widen exposure to fix availability; separate legacy listener with source ACL; investigate the access as a security incident |
| F7 | Documentation and version control bypassed; nobody could see the current intended state | Diagrams/SOP updates and MR reference required to close a change; protected `main` branch |

</details>

## 12. Final Solution

- PIR with timeline (239 minutes payment impact, about 2 h 22 min of Internet exposure of the settlement API),
  root causes and corrective actions.
- Corrective RFC [data/rfc-0614.yaml](data/rfc-0614.yaml) (READY) and configuration
  [configs/haproxy-final.conf](configs/haproxy-final.conf).
- Procedure changes: emergency criteria, no self-approval, rollback triggers in every RFC, protected branch with
  review, incident-time change logging, legacy-client inventory and an exception register with expiry dates.

## 13. Lessons Learned

- Security changes can cause availability incidents; impact analysis must include old clients and monitors.
- The backout plan is useless if nobody decides to use it — write the trigger down.
- Pressure during an outage produces the riskiest changes; fail forward needs the same review as any change.
- Version control and documentation are evidence: they make the PIR possible and the next change safer.

## 14. Cleanup and Reset

Nothing is installed by the analysis. If you replayed the configurations on LB01:

```bash
sudo cp /etc/haproxy/haproxy.cfg.lab-orig /etc/haproxy/haproxy.cfg && sudo haproxy -c -f /etc/haproxy/haproxy.cfg && sudo systemctl reload haproxy
sudo ip addr del 10.0.100.11/24 dev eth0 2>/dev/null
```

Revert LB01 and TERM01 to their snapshots, and delete your PIR drafts if you want to repeat the exercise.
