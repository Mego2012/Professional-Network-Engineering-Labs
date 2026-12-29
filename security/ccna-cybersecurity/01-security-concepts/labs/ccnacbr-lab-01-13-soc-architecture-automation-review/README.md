# Lab 01-13 — SOC Architecture and Automation Review

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-01-13-soc-architecture-automation-review` |
| Track / Module | Security — CCNA Cybersecurity — [01 Security Concepts](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | Any analyst workstation (VM or physical) with Python 3.10+ and PyYAML |
| Requirements | Python 3, PyYAML (`python3-yaml`); optional Git |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 1.2.a–f, 1.3.c, 1.3.e, 1.3.f, 1.3.h, 1.3.i |
| Validation status | Static review. `soc_review.py` was executed on the as-found and the reference target files while writing the lab; section 10 output is real. Product names are examples of free/open-source tools, not recommendations of specific versions |

## 1. Objective

- Inventory the **security deployments** of an organisation — network, endpoint and application systems; **agent-based
  vs agentless** protection; **legacy antivirus vs antimalware/EDR**; **SIEM, SOAR and log management**;
  **containers and virtual machines**; **cloud** — and judge them against detection needs (1.2.a–f).
- Measure **detection use-case coverage** (which threats can the SOC actually see, on which assets).
- Review **run book automation** (SOAR playbooks) for unsafe actions: automatic containment of critical systems,
  missing approvals, rollback, expiry, timeouts, public sample submission, inline credentials, low-confidence
  blocking (1.3.e).
- Assess the SOC's **malware analysis** and **reverse engineering** services and its **DevSecOps** practice for
  detection content ("detection-as-code") (1.3.c, 1.3.f, 1.3.i).
- **Threat-model** the SOAR platform itself (1.3.h).
- Produce a target architecture that reaches **≥ 90 % use-case coverage and zero HIGH findings**.

## 2. Scenario

You join corp.example.com as SOC lead. The board asks: "If ransomware or a data thief hits us, will we see it, and
will our automation help or hurt?" The current state is documented as code: `data/architecture.yaml`,
`data/use-cases.yaml` and four run books in `playbooks/`. Review them, report the gaps with priorities, and propose
the target state in the same format so the review can be re-run in CI after every change.

## 3. Required Devices

| Device | Role | Requirement |
|---|---|---|
| ANALYST01 | Review workstation | Python 3.10+, PyYAML |

## 4. Topology

Current architecture as described in `data/architecture.yaml`:

```mermaid
flowchart LR
    subgraph Endpoints
      WS["900 workstations<br/>EDR agent"]
      LS["120 Linux servers<br/>legacy AV"]
      DC["4 DCs<br/>EDR agent"]
      DB["2 payment DBs<br/>no agent, no logs"]
      OT["15 OT HMIs<br/>agentless scan, no logs"]
      K8S["12 Kubernetes nodes<br/>EDR agent, no runtime sensor"]
    end
    subgraph Cloud["IaaS cloud"]
      CW["40 workloads<br/>no agent, no logs"]
      CP["Control plane<br/>CSPM only, logs not in SIEM"]
    end
    Z["Zeek at internet edge<br/>(no east-west)"]
    SIEM["SIEM 30 days"]
    SOAR["SOAR<br/>4 run books"]
    SB["Public online sandbox"]
    WS & LS & DC & K8S & Z --> SIEM
    SIEM --> SOAR
    SOAR -->|"isolate, disable, block"| WS
    SOAR -->|"uploads samples"| SB
```

## 5. IP Addressing Table

Not applicable — architecture review on documents and code. Network zones are named in `architecture.yaml`.

## 6. VLAN Table

Not applicable.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/architecture.yaml](data/architecture.yaml) | Current deployments, data sources, retention, cloud, containers, malware analysis, detection engineering |
| [data/use-cases.yaml](data/use-cases.yaml) | Ten detection use cases with required data sources and asset classes |
| [playbooks/](playbooks/) | Four SOAR run books: `phishing-triage`, `ransomware-contain`, `malware-sandbox`, `ioc-block` |
| [scripts/soc_review.py](scripts/soc_review.py) | Coverage and design checks plus run-book lint |
| [solution/](solution/) | Reference target architecture and corrected run books — open only after Task 6 |

## 8. Implementation Steps

**Task 1 — Read before you run**

Read `architecture.yaml` and the four run books. For each asset class write: agent-based or agentless, prevention
or detection, what the SOC loses when logs are not in the SIEM. Why can't the OT HMIs or network devices take an
agent, and what is the risk of *active* agentless scanning on OT?

**Task 2 — Run the review**

```bash
python3 scripts/soc_review.py; echo "exit=$?"
```

Group the findings by topic (1.2.a–f, 1.3.c–i). For each HIGH finding write one sentence on the business impact.

**Task 3 — Legacy AV vs antimalware/EDR (1.2.c)**

Explain why UC01 (ransomware burst) is not covered on Linux servers although they "have antivirus". Use lab 01-08's
comparison (hash signature vs content rule vs behaviour) as evidence.

**Task 4 — Containers, VMs and cloud (1.2.e, 1.2.f)**

1. The Kubernetes nodes have an EDR agent. Why does UC08 (container escape / unexpected process in a pod) still need a
   container-aware runtime sensor and an admission policy? Compare with a VM, where the hypervisor isolates kernels.
2. With CSPM enabled, why is UC07 (cloud access-key misuse) still blind? Which shared-responsibility items are the
   customer's here?

**Task 5 — Run books (1.3.e) and the SOAR threat model (1.3.h)**

1. Walk through `ransomware-contain.yaml`: what happens to payment processing at 02:00 on a false positive?
   Re-design it: automatic for workstations, approval for servers and crown jewels, rollback for every destructive step.
2. `ioc-block.yaml`: what happens when a feed lists a shared CDN address with confidence 10?
3. `malware-sandbox.yaml`: two separate problems — which TLP/confidentiality rule does a public upload break, and why
   is an inline API key in a run book worse than in an ordinary script?
4. Threat-model the SOAR server with STRIDE (it holds credentials for EDR, firewall and mail): at least one threat
   per letter and a mitigation each.

**Task 6 — Malware analysis, RE and detection-as-code (1.3.c, 1.3.f, 1.3.i)**

Describe the target service: internal isolated sandbox (for example CAPE), an isolated RE workstation (Ghidra) for
L3 analysts, and detection rules in Git with CI tests (YAML lint, rule unit tests against sample events, peer review)
— the DevSecOps pipeline applied to SOC content.

**Task 7 — Target state**

Copy `data/architecture.yaml` and the run books to `target/`, change them until the review passes, and run:

```bash
python3 scripts/soc_review.py --arch target/architecture.yaml --playbooks target/playbooks; echo "exit=$?"
```

Then compare with `solution/` and justify any difference (cost, OT constraints, phasing).

## 9. Verification

| # | Success criterion | Check |
|---|---|---|
| 1 | As-found review reproduced: coverage 57 %, HIGH 14 / MEDIUM 14 / LOW 4 | Section 10 |
| 2 | Every HIGH finding has an owner, a fix and a business-impact sentence | Review report |
| 3 | Target review exits 0: coverage ≥ 90 %, no HIGH findings | `soc_review.py --arch target/...` |
| 4 | `ransomware-contain` in the target has approval before server/crown-jewel isolation and account disablement, and rollback for each | Lint section "OK" plus peer review |
| 5 | SOAR STRIDE table: six letters, each with a mitigation | Review report |
| 6 | Three limitations of the review script named (see section 12) | Review report |

## 10. Expected Output

Real output, as-found:

```text
$ python3 scripts/soc_review.py
1. Endpoint protection and log coverage
   windows-workstations    900  edr-agent                       siem=yes medium
   linux-servers           120  legacy-av                       siem=yes high
   domain-controllers        4  edr-agent                       siem=yes crown-jewel
   payment-db                2  none                            siem=NO  crown-jewel
   ot-hmi                   15  agentless-scan                  siem=NO  high
   network-devices          60  agentless-snmp-syslog           siem=yes high
   kubernetes-nodes         12  edr-agent                       siem=yes high
   cloud-workloads          40  none                            siem=NO  high
   EDR agent coverage: 916/1153 assets = 79%

2. Detection use-case coverage (asset classes covered / required)
   UC01 PARTIAL 1/2  Ransomware encryption burst on endpoints  (gap: linux-servers)
   UC02 FULL    2/2  Brute force and password spraying
   UC03 PARTIAL 1/3  Lateral movement (SMB/RDP/WinRM) between internal hosts  (gap: linux-servers, payment-db)
   UC04 FULL    1/1  DNS tunnelling
   UC05 FULL    1/1  Data exfiltration over HTTPS (traffic profile)
   UC06 FULL    1/1  Malicious attachment opened
   UC07 NONE    0/1  Cloud access key misuse  (gap: cloud-workloads)
   UC08 NONE    0/1  Container escape / unexpected process in a pod  (gap: kubernetes-nodes)
   UC09 NONE    0/1  Database bulk export by a privileged account  (gap: payment-db)
   UC10 FULL    1/1  Unauthorised change on network devices
   Use-case coverage: 8/14 = 57%

3. Design checks
   HIGH   1.2.d  log retention: 30 d kept < required 365 d
   MEDIUM 1.2.a  east-west sensor: none
   HIGH   1.2.f  cloud control-plane logs: not in the SIEM
   MEDIUM 1.2.f  cloud workload protection: none (CWPP)
   MEDIUM 1.2.e  container runtime sensor: none
   MEDIUM 1.2.e  container admission policy: none (unscanned or privileged pods allowed)
   HIGH   1.3.c  malware sandbox: samples go to a PUBLIC sandbox
   LOW    1.3.f  reverse engineering: ad hoc only
   MEDIUM 1.3.i  detection-as-code: rules not in Git with CI tests
   LOW    1.3.h  threat model for new sources: not done

4. SOAR run-book lint (1.3.e)
   ioc-block
      HIGH   filter: blocks indicators with confidence 0 (no allowlist check)
      MEDIUM block: block_ip has no rollback
      MEDIUM block: block never expires
   malware-sandbox
      LOW    submit: external step without timeout
      HIGH   submit: file submitted to a public service (confidentiality, TLP)
      LOW    verdict: external step without timeout
      HIGH   credential 'sandbox_api_key' stored inline in the run book
   phishing-triage      OK
   ransomware-contain
      HIGH   isolate: isolate_host without a human approval step on crown-jewel assets
      MEDIUM isolate: isolate_host has no rollback
      HIGH   disable: disable_account without a human approval step
      MEDIUM disable: disable_account has no rollback

Summary: use-case coverage 57%, findings HIGH=14 MEDIUM=14 LOW=4
```

Real output, reference target (`--arch solution/architecture-target.yaml --playbooks solution/playbooks`), last lines:

```text
   Use-case coverage: 14/14 = 100%
...
   ioc-block            OK
   malware-sandbox      OK
   phishing-triage      OK
   ransomware-contain   OK

Summary: use-case coverage 100%, findings HIGH=0 MEDIUM=0 LOW=0
```

## 11. Troubleshooting Scenarios

The as-found design contains these planted faults. Find each from the review output or by reading the files:

| # | Symptom |
|---|---|
| T1 | UC01 partial although every server "has antivirus" |
| T2 | UC09 none and payment-db flagged twice |
| T3 | A breach discovered after 4 months cannot be investigated |
| T4 | UC07 none although CSPM is enabled |
| T5 | UC08 none although Kubernetes nodes run EDR |
| T6 | Analysts' uploads appear in public search results; the attacker notices and changes infrastructure |
| T7 | A ransomware false positive at night stops payment processing |
| T8 | After a TI feed update, customers cannot reach the web shop's CDN |
| T9 | The script reports phishing-triage "OK" — is it? |

<details><summary>Answer key</summary>

| # | Root cause | Fix | Topic |
|---|---|---|---|
| T1 | Linux servers run signature-only legacy AV; no behavioural telemetry for encryption bursts | EDR/antimalware with behaviour detection (or auditd + rules) on servers | 1.2.c, 1.2.b |
| T2 | No agent and no logs on the crown-jewel DB | DB audit logs to SIEM + EDR agent (or agentless DB activity monitoring) | 1.2.b, 1.2.d |
| T3 | SIEM keeps 30 days, policy needs 365 | 90 days hot + archive to 365; log management ≠ SIEM | 1.2.d |
| T4 | CSPM finds misconfigurations, not misuse; control-plane audit logs are not collected | Forward control-plane logs to the SIEM; add CWPP for workloads | 1.2.f |
| T5 | Host EDR does not understand pods/namespaces; nothing stops privileged or unscanned pods | Container runtime sensor (e.g. Falco) and admission policy (e.g. Kyverno) | 1.2.e |
| T6 | `malware-sandbox` submits to a public service (`visibility: public`) — breaks TLP and tips off the actor | Internal isolated sandbox; look up hashes first; private submissions only | 1.3.c |
| T7 | `ransomware-contain` isolates servers and crown jewels and disables accounts with no approval and no rollback | Auto-isolate workstations only; approval + rollback for servers/crown jewels and accounts | 1.3.e |
| T8 | `ioc-block` blocks any indicator (confidence 0), no allowlist, never expires | Confidence ≥ 70, allowlist (CDN/cloud/partners/own ranges), expiry and rollback | 1.3.e |
| T9 | The lint checks only what it was written to check: phishing-triage relies on one internal TI source and purges mail from *all* mailboxes on L2 approval — acceptable here, but OT active scanning (T1 note), credential scope of the SOAR server and the review script itself are not checked | Manual review and a STRIDE model of the SOAR platform; treat the review script as detection-as-code with its own tests | 1.3.h, 1.3.i |

</details>

## 12. Final Solution

The reference target in `solution/` closes every gap: EDR on Linux servers, payment DBs and cloud workloads;
passive OT monitoring with logs to the SIEM; east-west Zeek; control-plane logs, CWPP, container runtime sensor and
admission policy; 90 + 275 days retention; internal sandbox and an RE workstation; detection rules in Git with CI
tests; corrected run books (approval, rollback, expiry, timeouts, private sandbox, vault references). Review result:
coverage 100 %, no findings.

**SOAR STRIDE (example):** S — stolen SOAR API token used to trigger actions → mTLS and short-lived tokens;
T — run book edited to exfiltrate data → run books in Git, signed, peer-reviewed; R — no record of who approved
→ approvals logged to the SIEM; I — vault secrets exposed in logs → secret masking; D — alert flood starves the
queue → rate limits and priorities; E — SOAR credentials are domain-admin → least-privilege service accounts per
integration.

**Script limitations:** it trusts the YAML (garbage in, garbage out); "covered" means a data source exists, not that
a working rule exists — test rules with sample events; severity weights are this SOC's policy, not a standard.

## 13. Lessons Learned

- Buying a control is not the same as covering a use case: measure coverage per threat and per asset class.
- Legacy AV, CSPM and host EDR each have blind spots that behaviour, control-plane and container-aware telemetry fill.
- Automation multiplies both good and bad decisions: approvals, rollback, expiry and allowlists make it safe.
- Treat SOC content (architecture, rules, run books) as code — versioned, tested and threat-modelled.

## 14. Cleanup and Reset

1. Delete your `target/` copy and review notes.
2. `git checkout -- data playbooks` if you edited the originals instead of a copy.
