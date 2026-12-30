# Lab 03-07 — Infrastructure as Code for Microservices: Policy Guardrails, Rendered Micro-Segmentation and Drift

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-03-07-iac-microservices-segmentation` |
| Track / Module | Security — CompTIA Security+ — [03 Security Architecture](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | One Ubuntu Server 24.04 VM (VirtualBox, Hyper-V, VMware Workstation) or a physical Linux host |
| Requirements | Ubuntu 24.04 (free) with Python 3 + PyYAML, nftables, iproute2, Git |
| Exam mapping | CompTIA Security+ SY0-801 — 3.1 (3.1.a, 3.1.b, 3.1.c), 3.2 (3.2.a) |
| Validation status | `iac_tool.py` (check, render, drift) and `deploy_test.sh` (network namespaces with the rendered nftables policy) were executed on Ubuntu 24.04 while writing the lab, for both stack files; outputs in section 10 are real |

## 1. Objective

- Describe a microservices platform as **infrastructure as code (IaC)** and explain why IaC improves
  repeatability, review and recovery (3.1.a, 3.1.b ease of recovery).
- Enforce **technical and business considerations** as policy-as-code guardrails: availability (replicas),
  **data sovereignty** (regions), **data classification** (encryption at rest), supply-chain risk (pinned images),
  exposure (3.1.b, 3.1.c).
- Render **logical segmentation** (micro-segmentation) automatically from declared service flows, deploy it and
  test it (3.1.a, 3.2.a security zones, device placement, attack surface).
- Detect **configuration drift** between code and the running firewall.
- Find six injected faults in a merge request (answer key in section 12).

## 2. Scenario

The shop platform consists of five services (gateway, catalog, orders, payments, orders database) in four zones.
The platform team keeps everything in `infra/stack.yaml`; a pipeline checks the file, renders the firewall policy
and deploys it. A developer opened a merge request (`infra/stack-faulty.yaml`) "to make debugging easier and save
cost". Meanwhile someone edited the live firewall by hand. Review both.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| IAC01 | Ubuntu Server 24.04 VM | Pipeline tools, namespace router `r7` and one namespace per service | Yes |

## 4. Topology

```mermaid
flowchart LR
    I["internet 203.0.113.50"] -- 443 --> G["gateway 10.0.50.11<br/>zone dmz"]
    G -- 8080 --> C["catalog 10.0.60.11<br/>zone app"]
    G -- 8080 --> O["orders 10.0.60.21<br/>zone app"]
    O -- 8443 --> P["payments 10.0.70.11<br/>zone pci"]
    O -- 5432 --> D["orders-db 10.0.80.11<br/>zone data"]
    M["monitoring 10.0.99.10"] -. 9100 .-> G & C & O & P & D
    R["r7: rendered nftables policy (default drop)"]
```

## 5. IP Addressing Table

| Service | Zone | Addresses (replicas) | Port |
|---|---|---|---|
| gateway | dmz 10.0.50.0/24 | 10.0.50.11–13 | 443 |
| catalog | app 10.0.60.0/24 | 10.0.60.11–12 | 8080 |
| orders | app 10.0.60.0/24 | 10.0.60.21–22 | 8080 |
| payments | pci 10.0.70.0/24 | 10.0.70.11–12 | 8443 |
| orders-db | data 10.0.80.0/24 | 10.0.80.11–12 | 5432 |
| monitoring | 10.0.99.0/24 | 10.0.99.10 | scrapes 9100 |
| internet | — | 203.0.113.50 | client |

`deploy_test.sh` builds the first replica of each service as a namespace behind router `r7`.

## 6. VLAN Table

| Zone | VLAN (physical equivalent) | Purpose |
|---|---|---|
| dmz | 50 | Internet-facing gateway |
| app | 60 | Application services |
| pci | 70 | Cardholder-data environment (smallest possible scope) |
| data | 80 | Databases |
| monitoring | 99 | Management/monitoring |

In the cloud these would be subnets with security groups; in Kubernetes, namespaces with network policies — the
logic rendered from the same flows is identical.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [infra/stack.yaml](infra/stack.yaml) | Approved platform definition |
| [infra/stack-faulty.yaml](infra/stack-faulty.yaml) | Merge request with six injected faults |
| [infra/live-fw01.nft](infra/live-fw01.nft) | Ruleset exported from the running firewall (with drift) |
| [scripts/iac_tool.py](scripts/iac_tool.py) | `check` (eight guardrails), `render` (nftables), `drift` |
| [scripts/deploy_test.sh](scripts/deploy_test.sh), [scripts/listen.py](scripts/listen.py) | Deploy rendered policy in namespaces and probe nine flows |

## 8. Implementation Steps

**Task 1 — Read the code.** In `infra/stack.yaml` identify for each service: zone, replicas, exposure, data
classification, region. Then read the guardrails P1–P8 in `scripts/iac_tool.py` and map each to a 3.1
consideration (for example P4 → availability/resilience, P5 → data sovereignty, P1 → risk/supply chain, P6 →
data classification).

**Task 2 — Pipeline on the approved stack.**

```bash
sudo apt-get install -y python3-yaml nftables
python3 scripts/iac_tool.py check infra/stack.yaml
python3 scripts/iac_tool.py render infra/stack.yaml | tee /tmp/microseg.nft
sudo nft -c -f /tmp/microseg.nft
sudo bash scripts/deploy_test.sh infra/stack.yaml up
sudo bash scripts/deploy_test.sh infra/stack.yaml test
sudo bash scripts/deploy_test.sh infra/stack.yaml down
```

The rendered policy permits exactly the declared flows; everything else is dropped and logged. Compare the
attack surface with a flat network where every service reaches every port.

**Task 3 — Review the merge request.** Run the guardrails and the deployment test on the faulty stack:

```bash
python3 scripts/iac_tool.py check infra/stack-faulty.yaml
sudo bash scripts/deploy_test.sh infra/stack-faulty.yaml up
sudo bash scripts/deploy_test.sh infra/stack-faulty.yaml test
sudo bash scripts/deploy_test.sh infra/stack-faulty.yaml down
```

Find all six faults, state the consideration each violates and decide: block the merge, or accept with a
documented risk? Then `git diff --no-index infra/stack.yaml infra/stack-faulty.yaml` to confirm.

**Task 4 — Drift.**

```bash
python3 scripts/iac_tool.py drift infra/stack.yaml infra/live-fw01.nft
```

Explain both differences and the correct response: re-deploy from code (the code is the source of truth) and, if
the analyst access is legitimate, add it through a reviewed change to `stack.yaml` — with a time limit.

**Task 5 — Microservices trade-offs.** Write five sentences: microservices give independent scaling and smaller
blast radius per service, but increase east-west traffic, number of identities and secrets, and the need for
service-to-service authentication (mTLS) and observability. Which of these does micro-segmentation solve, and
which not?

## 9. Verification

| # | Success criterion | Measure |
|---|---|---|
| 1 | Approved stack: 27 checks pass; rendered ruleset passes `nft -c` | Commands |
| 2 | Deployment test of approved stack: exactly 5 of 9 probes allowed, matching declared flows | `deploy_test.sh test` |
| 3 | All six faults found and mapped to a consideration before reading section 12 | Notes |
| 4 | Faulty stack deployment shows `gateway -> orders-db:5432 allowed` | `deploy_test.sh test` |
| 5 | Both drift items explained with the corrective action | Notes |

## 10. Expected Output

Real output (Ubuntu 24.04, nftables, network namespaces):

```text
$ python3 scripts/iac_tool.py check infra/stack.yaml
27 passed, 0 failed

$ sudo bash scripts/deploy_test.sh infra/stack.yaml test
internet    -> 10.0.50.11:443    allowed
internet    -> 10.0.60.21:8080   blocked
gateway     -> 10.0.60.21:8080   allowed
gateway     -> 10.0.80.11:5432   blocked
orders      -> 10.0.80.11:5432   allowed
orders      -> 10.0.70.11:8443   allowed
catalog     -> 10.0.70.11:8443   blocked
monitoring  -> 10.0.80.11:9100   allowed
monitoring  -> 10.0.80.11:5432   blocked

$ python3 scripts/iac_tool.py check infra/stack-faulty.yaml
FAIL  P1 pinned image                    catalog: tag 'latest'
FAIL  P2 public exposure                 orders: zone app, ports [8080, 22]
FAIL  P3 no admin ports in services      orders: ports [8080, 22]
FAIL  P4 availability (replicas >= 2)    payments: 1 replica(s)
FAIL  P5 data sovereignty                orders-db: region us-east
FAIL  P6 encryption at rest              orders-db: False
FAIL  P7 no zone skipping                gateway(dmz) -> orders-db(data):5432
23 passed, 7 failed

$ sudo bash scripts/deploy_test.sh infra/stack-faulty.yaml test
internet    -> 10.0.50.11:443    allowed
internet    -> 10.0.60.21:8080   blocked
gateway     -> 10.0.60.21:8080   allowed
gateway     -> 10.0.80.11:5432   allowed
orders      -> 10.0.80.11:5432   allowed
orders      -> 10.0.70.11:8443   allowed
catalog     -> 10.0.70.11:8443   blocked
monitoring  -> 10.0.80.11:9100   allowed
monitoring  -> 10.0.80.11:5432   blocked

$ python3 scripts/iac_tool.py drift infra/stack.yaml infra/live-fw01.nft
--- rendered-from-code
+++ live
-    set payments { type ipv4_addr; elements = { 10.0.70.11, 10.0.70.12 } }
+    set payments { type ipv4_addr; elements = { 10.0.70.11 } }
+        ip saddr 10.0.10.0/24 ip daddr @orders_db tcp dport 5432 accept comment "temp: reporting analyst (ticket 4471)"
```

Rendered policy (approved stack, excerpt):

```text
# RENDERED by iac_tool.py from stack.yaml - do not edit by hand
table inet microseg {
    set gateway { type ipv4_addr; elements = { 10.0.50.11, 10.0.50.12, 10.0.50.13 } }
    set catalog { type ipv4_addr; elements = { 10.0.60.11, 10.0.60.12 } }
    ...
    chain forward {
        type filter hook forward priority filter; policy drop;
        ct state established,related accept
        ct state invalid drop
        ip saddr 0.0.0.0/0 ip daddr @gateway tcp dport 443 accept comment "internet->gateway"
        ip saddr @gateway ip daddr @catalog tcp dport 8080 accept comment "gateway->catalog"
        ip saddr @gateway ip daddr @orders tcp dport 8080 accept comment "gateway->orders"
        ip saddr @orders ip daddr @payments tcp dport 8443 accept comment "orders->payments"
        ...
        log prefix "microseg-drop " drop
    }
}
```

## 11. Troubleshooting Scenarios

| # | Symptom | Hint |
|---|---|---|
| F1–F6 | Guardrail failures on the merge request | Seven failed checks come from six changes — one change trips two guardrails |
| T1 | `deploy_test.sh up` fails with `File exists` | A previous run was not cleaned up: run `down` first |
| T2 | All probes blocked, even declared ones | Router forwarding disabled or ruleset not loaded: `ip netns exec r7 nft list ruleset` |
| T3 | `drift` reports differences after every deploy | Somebody's tooling reorders rules; render deterministically and export with the same format |
| T4 | A new service is unreachable after merge | Flow missing in `flows` — default deny works as designed; add the flow in code |

## 12. Final Solution

Answer key for `stack-faulty.yaml`:

| Fault | Change | Guardrail | Consideration violated | Fix |
|---|---|---|---|---|
| F1 | `catalog:latest` | P1 | Risk / supply chain, ease of recovery (cannot redeploy the same version) | Pin `catalog:1.9.0` (or a digest) |
| F2 | orders `public: true` | P2 | Attack surface, device placement (app zone service exposed) | Remove; publish only through the gateway |
| F3 | orders port 22 | P3 (and P2) | Attack surface; SSH into containers bypasses IaC | Remove; debug via logs/ephemeral debug containers |
| F4 | payments `replicas: 1` | P4 | Availability/resilience of a restricted-data service | 2 or more replicas |
| F5 | orders-db `encrypted_at_rest: false` | P6 | Data classification (confidential) | `true` |
| F6 | orders-db `region: us-east` and `gateway -> orders-db` flow | P5, P7 | Data sovereignty; zone skipping lets a compromised DMZ host reach data directly | Region in `allowed_regions`; remove the flow |

Drift on FW01: the payments set lost a replica address (the second payments instance cannot receive traffic — an
availability fault) and a manual "temporary" rule exposes the database to the user network. Re-deploy from code;
handle the analyst's need with a reviewed, time-limited change (or a read-only reporting replica).

## 13. Lessons Learned

- IaC turns architecture decisions into reviewable, testable, repeatable code; recovery becomes "redeploy".
- Guardrails encode technical and business considerations so reviewers do not have to remember them.
- Rendering segmentation from declared flows keeps the firewall aligned with the architecture; drift detection
  catches what bypasses the pipeline.
- Microservices shrink blast radius per service but multiply east-west paths — segment and authenticate them.

## 14. Cleanup and Reset

```bash
sudo bash scripts/deploy_test.sh infra/stack.yaml down
rm -f /tmp/microseg.nft
```
