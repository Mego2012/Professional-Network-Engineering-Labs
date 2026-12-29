# Lab 01-04 — Change Management Basics: Change Request, CAB, Backout Plan and Version Control for an Allow List

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-01-04-change-management-basics` |
| Track / Module | Security — CompTIA Security+ — [01 General Security Concepts](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 90 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation or physical lab hosts |
| Requirements | Git 2.30+, Python 3.10+ with PyYAML (python3-yaml); optional Ubuntu Server 24.04 VM with nginx for the live deployment (all free) |
| Exam mapping | CompTIA Security+ SY0-801 — 1.2 (1.2.a, 1.2.b, 1.2.c, 1.2.d) |
| Validation status | `change_check.py` and `version_control_demo.sh` were executed (Python 3.13, Git 2.4x) while writing the lab; their output in section 10 is real. The nginx deployment on PROXY01 is static review with representative output |

## 1. Objective

- Write a change request (RFC) that contains every element a **change advisory board (CAB)** needs: **ownership**,
  **stakeholders**, **impact analysis**, **test results**, **backout plan**, **maintenance window** and the
  **approval process** (1.2.a).
- Identify the **technical implications** of a small change: **allow list/deny list** edits, **service restart**
  vs reload, **downtime**, **dependencies**, **legacy applications** and **restricted activities** (1.2.b).
- Keep **documentation** in step with the change: **updated diagrams** and **updated policies/procedures** (1.2.c).
- Use **version control** (Git branch, review, tag, revert) so that the change is traceable and the backout is a
  single command (1.2.d).

## 2. Scenario

Corp Example opened branch office BR2 (10.2.10.0/24). Its users get HTTP 403 from the intranet reverse proxy
PROXY01, which only accepts listed source networks. The network team also noticed that a partner range whose
contract ended in October is still allowed. They submitted `data/rfc-0412-draft.yaml` to the CAB. You review it
with the change linter, fix it, implement the change through Git, and practise the backout.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| ADMIN01 | Any OS with Git and Python 3 + PyYAML | Config repository, change linter | Yes |
| PROXY01 | Ubuntu Server 24.04 VM with nginx (optional) | Reverse proxy with the allow list | Yes |
| BR2-PC | Any small Linux VM (optional) | Test client 10.2.10.50 | Yes |

## 4. Topology

```mermaid
flowchart LR
    HQ["HQ users<br/>10.0.10.0/24"] --> P["PROXY01<br/>10.0.100.10<br/>nginx allow list"]
    BR2["BR2-PC 10.2.10.50<br/>(new branch)"] -- "403 before RFC-0412" --> P
    PT["Retired partner<br/>198.51.100.0/24"] -. "must be denied" .-> P
    P -- "tcp/8080" --> B["hr-legacy / intranet backend<br/>10.0.100.30"]
    A["ADMIN01 10.0.99.10<br/>proxy-config Git repo"] -- "git pull tag rfc-0412" --> P
```

## 5. IP Addressing Table

| Device / network | Address | Description |
|---|---|---|
| PROXY01 | 10.0.100.10/24 | Reverse proxy, TLS termination |
| Backend | 10.0.100.30/24 | hr-legacy (Java 8) and intranet app |
| ADMIN01 | 10.0.99.10/24 | Management network |
| HQ users | 10.0.10.0/24 | Allowed |
| BR1 users | 10.1.10.0/24 | Allowed |
| BR2 users | 10.2.10.0/24 | To be allowed (BR2-PC 10.2.10.50) |
| Retired partner | 198.51.100.0/24 (RFC 5737) | To be denied |

## 6. VLAN Table

Not applicable — the lab is about the change process; in a single-host lab you can simulate BR2 by adding a
secondary address `10.2.10.50/24` to a test VM on the same host-only network.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/rfc-0412-draft.yaml](data/rfc-0412-draft.yaml) | The change request as first submitted (deliberate gaps) |
| [data/rfc-0412-final.yaml](data/rfc-0412-final.yaml) | Reference corrected RFC (open after Task 3) |
| [scripts/change_check.py](scripts/change_check.py) | Change request linter (policy: windows, freeze, CAB quorum, technical and documentation checks) |
| [configs/allowlist.conf](configs/allowlist.conf), [configs/allowlist.conf.rfc-0412](configs/allowlist.conf.rfc-0412) | Allow list before and after |
| [configs/intranet.conf](configs/intranet.conf) | nginx server block that includes the allow list |
| [scripts/version_control_demo.sh](scripts/version_control_demo.sh) | Branch → review → merge/tag → revert, in a throw-away repository |

## 8. Implementation Steps

**Task 1 — Understand the process.** The change life cycle used in this lab:

```mermaid
flowchart LR
    R["Request (RFC)<br/>owner + stakeholders"] --> I["Impact analysis<br/>+ test in staging"]
    I --> C{"CAB approval<br/>(normal/major)"}
    C -- "rejected / more info" --> R
    C -- "approved" --> W["Implement in the<br/>maintenance window"]
    W --> V{"Verification OK?"}
    V -- "no: trigger met" --> B["Backout plan<br/>(or approved fail forward)"]
    V -- "yes" --> D["Close: update diagrams,<br/>policies/SOPs, CMDB"]
    B --> D
```

**Task 2 — Lint the draft.**

```bash
pip install pyyaml          # or: sudo apt install python3-yaml
python3 scripts/change_check.py data/rfc-0412-draft.yaml
```

For every BLOCK finding, write one sentence on *why the CAB cares*. Examples: tests in production are not test
results; a "restart" of nginx drops every session while `reload` is graceful; the owner approving their own change
removes separation of duties; `0.0.0.0/0` in an allow list turns the control off.

**Task 3 — Fix the RFC.** Copy the draft to `my-rfc.yaml`, correct it until the linter says `READY`, then compare
with `data/rfc-0412-final.yaml`. Decide: the policy has a freeze from 2026-12-20 to 2027-01-03 and windows Sat/Sun
22:00–04:00 and Wed 21:00–23:00 — which slot do you request? Is this a *standard* change (pre-approved, follows an
SOP) or a *normal* change? (Normal: it widens access, so the CAB must decide.)

**Task 4 — Version control.**

```bash
bash scripts/version_control_demo.sh ~/proxy-config
cd ~/proxy-config && git log --oneline --decorate --graph --all
```

The script commits the baseline and tags it `pre-rfc-0412`, makes the change on branch `rfc-0412` **together
with** the SOP revision and the updated diagram, merges with a message that references the CAB, tags
`rfc-0412`, and finally performs the backout with `git revert` (history is kept; nothing is rewritten). Note that
the allow list now starts with an explicit `deny 198.51.100.0/24` — nginx evaluates `allow`/`deny` in order and
the first match wins.

**Task 5 — Deploy on PROXY01 (optional VM).**

```bash
sudo apt install -y nginx git
sudo git clone ~/proxy-config /etc/nginx/proxy-config        # or clone from ADMIN01 over SSH
sudo git -C /etc/nginx/proxy-config checkout rfc-0412
sudo ln -sf /etc/nginx/proxy-config/conf.d/allowlist.inc /etc/nginx/conf.d/allowlist.inc
sudo nginx -t && sudo systemctl reload nginx                  # reload, not restart
curl -sk -o /dev/null -w '%{http_code}\n' --interface 10.2.10.50 https://intranet.corp.example.com/
```

Before the change BR2 gets 403; after it 200 (or 502 if no backend runs — the allow list still passed). From an
address in 198.51.100.0/24 (secondary address on a test VM) you get 403.

**Task 6 — Practise the backout.** Check out `pre-rfc-0412`, `nginx -t`, reload, and confirm the old behaviour.
Then return to `rfc-0412`. Time both operations — that number belongs in the RFC as the backout duration.

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Draft RFC: linter reports 11 blocking findings and you explained each | Task 2 notes |
| 2 | Your RFC passes with `READY: 0 blocking` | `change_check.py my-rfc.yaml` exit 0 |
| 3 | Git history shows baseline tag, change branch with config + SOP + diagram in one commit, merge tag, revert | `git log --graph --decorate` |
| 4 | `git diff pre-rfc-0412 -- conf.d` is empty after the revert | Script output |
| 5 | (VM) BR2 gets 200/502, partner range 403, `systemctl status nginx` shows no restart (same main PID) | `curl`, `systemctl show -p MainPID nginx` |

## 10. Expected Output

Real output:

```text
$ python3 scripts/change_check.py data/rfc-0412-draft.yaml
RFC-0412  Allow branch office BR2 to reach the intranet reverse proxy  [normal]
  WARN  owner should be a named person, not a team
  WARN  no business/service-owner stakeholder listed
  BLOCK impact_analysis.expected_downtime_min missing
  BLOCK impact_analysis.security_impact missing
  BLOCK test_results must come from a non-production environment
  BLOCK backout plan has no steps
  WARN  backout plan has no decision trigger (when do we roll back?)
  WARN  backout plan not tested
  BLOCK Tue 2027-01-12 14:00-14:30 is outside every maintenance window
  BLOCK normal change needs 2 CAB approvals, has 1
  BLOCK change owner approved their own change (separation of duties)
  BLOCK a service restart causes downtime but expected_downtime_min is 0
  WARN  no dependencies listed (DNS, auth, database, upstream apps?)
  BLOCK legacy systems affected but no legacy_mitigation documented
  BLOCK allow_list_changes contains '0.0.0.0/0' - an allow/deny list entry must be specific
  WARN  documentation.diagrams_updated not set
  WARN  documentation.policies_procedures_updated not set
  BLOCK documentation.version_control_ref not set
  => NOT READY: 11 blocking, 7 warning(s)

$ python3 scripts/change_check.py data/rfc-0412-final.yaml
RFC-0412  Allow branch office BR2 to reach the intranet reverse proxy  [normal]
  => READY: 0 blocking, 0 warning(s)

$ bash scripts/version_control_demo.sh ~/proxy-config
== baseline
75e7f2c (HEAD -> main, tag: pre-rfc-0412) Baseline proxy configuration
== change under review (git diff main --stat)
 conf.d/allowlist.inc | 4 +++-
 docs/SOP-NET-07.md   | 2 +-
 docs/diagram.mmd     | 3 ++-
 3 files changed, 6 insertions(+), 3 deletions(-)
== allow list diff
+# RFC-0412 (2027-01-13): BR2 added, retired partner range moved to the deny list.
+deny  198.51.100.0/24;   # retired partner extranet - explicit deny for audit visibility
+allow 10.2.10.0/24;      # BR2 users (RFC-0412)
-allow 198.51.100.0/24;   # partner extranet (contract ended 2026-10-31)
== deployed
*   5fcc0b5 (HEAD -> main, tag: rfc-0412) Merge RFC-0412 (CAB 2027-01-11)
|\
| * df2594e (rfc-0412) RFC-0412: allow BR2, deny retired partner range; update SOP-NET-07 and diagram
|/
* 75e7f2c (tag: pre-rfc-0412) Baseline proxy configuration
== backout: return the running config to the pre-change tag without rewriting history
(empty diff = config identical to pre-rfc-0412)
048d1e6 Revert "Merge RFC-0412 (CAB 2027-01-11)"
5fcc0b5 Merge RFC-0412 (CAB 2027-01-11)
75e7f2c Baseline proxy configuration
```

Commit hashes differ on every run. Representative PROXY01 output:

```text
$ sudo nginx -t
nginx: the configuration file /etc/nginx/nginx.conf syntax is ok
nginx: configuration file /etc/nginx/nginx.conf test is successful
$ curl -sk -o /dev/null -w '%{http_code}\n' --interface 10.2.10.50 https://intranet.corp.example.com/
502
$ tail -1 /var/log/nginx/error.log
... access forbidden by rule, client: 198.51.100.20, server: intranet.corp.example.com ...
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause and fix |
|---|---|---|---|---|
| T1 | Put `deny 198.51.100.0/24;` **after** `deny all;` | Partner is denied but the explicit deny never logs as the matching rule; future edits become confusing | `nginx -T \| grep -n 'allow\|deny'` | Order matters — first match wins. Specific denies first, `deny all` last |
| T2 | Add `allow 10.2.10.0/24` without the semicolon | `nginx -t` fails; if someone ran `restart` instead of `reload`, the proxy is **down** | `nginx -t`, `journalctl -u nginx` | Syntax error. Always `nginx -t` first; `reload` keeps the old workers if the new config is invalid |
| T3 | Edit the file directly on PROXY01 during the window | Git and the server disagree; the next deployment silently removes the fix | `git -C /etc/nginx/proxy-config status` | Out-of-band change. All changes go through the repository; detect drift with `git status` in monitoring |
| T4 | Schedule the RFC for 2026-12-30 | Linter: *change freeze* | `change_check.py` | Only emergency changes during the freeze; otherwise move the date |

## 12. Final Solution

- `my-rfc.yaml` equivalent to [data/rfc-0412-final.yaml](data/rfc-0412-final.yaml): named owner, business
  stakeholders, impact analysis with security impact, staging test evidence, tested backout with a trigger, slot
  Wed 2027-01-13 21:00–22:00, two CAB approvals that do not include the owner, `reload` instead of restart,
  dependencies and legacy mitigation, documentation and version-control references.
- Allow list [configs/allowlist.conf.rfc-0412](configs/allowlist.conf.rfc-0412) deployed from tag `rfc-0412`.
- Backout proven with `git revert` / tag checkout.

## 13. Lessons Learned

- Change management is a security control: most outages and many exposures start as unreviewed changes.
- The backout plan needs a **trigger** and a **tested** procedure; fail forward is a decision someone approves, not
  a default.
- Prefer reloads to restarts and know every dependency before the window.
- A change is not finished until diagrams, SOPs and the repository match production.

## 14. Cleanup and Reset

```bash
rm -rf ~/proxy-config my-rfc.yaml
# PROXY01 (optional VM): remove the lab config or revert the snapshot
sudo rm -f /etc/nginx/conf.d/allowlist.inc && sudo rm -rf /etc/nginx/proxy-config && sudo systemctl reload nginx
```

Remove the secondary test addresses (`sudo ip addr del 10.2.10.50/24 dev eth0`) from test VMs.
