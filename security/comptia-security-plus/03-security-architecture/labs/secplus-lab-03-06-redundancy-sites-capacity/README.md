# Lab 03-06 — Redundancy, Sites and Capacity: Load-Balancer Failover, Power Bridging, Site Selection and Growth

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-03-06-redundancy-sites-capacity` |
| Track / Module | Security — CompTIA Security+ — [03 Security Architecture](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 90 minutes |
| Platforms | One Ubuntu Server 24.04 VM (VirtualBox, Hyper-V, VMware Workstation) or a physical Linux host |
| Requirements | Ubuntu 24.04 (free) with HAProxy 2.8, Python 3 + PyYAML, curl |
| Exam mapping | CompTIA Security+ SY0-801 — 3.4 (3.4.a, 3.4.b, 3.4.c, 3.4.f, 3.4.h, 3.4.i) |
| Validation status | `haproxy -c` passed for the configuration (HAProxy 2.8.30); `failover_test.sh` and `resilience_calc.py` were executed on Ubuntu 24.04 while writing the lab — outputs in section 10 are real |

## 1. Objective

- Build **redundancy** with a **load balancer**, health checks and a backup server; relate it to **clustering**,
  **autoscaling**, **high availability** and **multicloud systems** (3.4.c).
- Run a **failover test** and a tabletop **simulation**, and explain **parallel processing** as a test method
  (3.4.f).
- Size **power** redundancy: **UPS** bridging time, **generator**, **redundant power supplies (RPS)**, **surge
  protectors** (3.4.c).
- Choose **hot, warm or cold sites** (and cloud equivalents) from RTO and cost, including **environmental**
  considerations (3.4.a).
- Explain **platform diversity** — vendor, hardware, virtualization — and when it helps (3.4.b).
- Connect all of this to **business continuity** and **capacity planning** for people, technology and
  infrastructure (3.4.h, 3.4.i).

## 2. Scenario

Corp Example's web shop runs on two web servers behind HAProxy, with a third server in the DR room. The board
asks three questions: "Does failover really work?", "How long do we survive a power cut?", and "Do we need a second
site, and what kind?" You answer with a measured failover test and a short resilience calculation.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| LB01 | Ubuntu Server 24.04 VM | HAProxy and three Python web backends on localhost ports | Yes |

## 4. Topology

```mermaid
flowchart LR
    C["curl loop<br/>(client)"] --> V["HAProxy web_vip<br/>127.0.0.1:8080"]
    V -- "roundrobin, httpchk /health" --> W1["web1 :9001"]
    V --> W2["web2 :9002"]
    V -. "backup (only if all active fail)" .-> W3["web3-dr :9003"]
    V --- ST["stats :8404/stats"]
```

## 5. IP Addressing Table

| Service | Address | Role |
|---|---|---|
| web_vip | 127.0.0.1:8080 | Load-balanced front end |
| web1 / web2 | 127.0.0.1:9001 / 9002 | Active pool members |
| web3-dr | 127.0.0.1:9003 | Backup member (DR room) |
| stats | 127.0.0.1:8404 | HAProxy statistics page |

In a VM build, replace the loopback ports with three servers in 10.0.50.0/24 — the configuration logic is the same.

## 6. VLAN Table

Not applicable — single host.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/haproxy-lab.conf](configs/haproxy-lab.conf) | Front end, pool with health checks, backup server, stats |
| [scripts/backend.py](scripts/backend.py) | Web backend; `/health` returns 503 when `<name>.down` exists (drain) |
| [scripts/failover_test.sh](scripts/failover_test.sh) | Four-phase failover test with request counting |
| [scripts/resilience_calc.py](scripts/resilience_calc.py), [data/resilience.yaml](data/resilience.yaml) | UPS bridging, site choice per RTO, capacity forecast |

## 8. Implementation Steps

**Task 1 — Read the configuration.** In `configs/haproxy-lab.conf` find: the balancing algorithm, the health check
(`/health` must return 200), detection timing (`inter 1s fall 2` → a dead server is removed after about 2 s), the
backup server, and `retries 2` + `option redispatch` (a failed request is retried on another server).

```bash
sudo apt-get install -y haproxy curl python3-yaml
haproxy -c -f configs/haproxy-lab.conf
```

**Task 2 — Failover test.**

```bash
bash scripts/failover_test.sh
```

Phases: normal; web1 process killed (crash); web2 health check fails (drain, like a maintenance flag); both
restored. Explain why phase 2 lost no requests (retry + redispatch), why web2 still served half of phase 3
(detection time), and why web3 kept serving at the start of phase 4 (`rise 2`). Open
`http://127.0.0.1:8404/stats` during a run to watch the states.

**Task 3 — Compare redundancy options.**

| Option | What it protects | What it does not |
|---|---|---|
| Load balancing (this lab) | Server/process failure, scale-out | Shared database, the load balancer itself (needs a pair + VRRP) |
| Clustering (active/passive, active/active) | Node failure with shared state | Logical corruption replicates |
| Autoscaling | Demand spikes, failed instances replaced | Bad releases scale too; costs can spike |
| High availability pair | Single device failure (firewalls, LBs) | Site loss |
| Multicloud systems | Provider/region outage, lock-in | Adds complexity, skills and cost |

**Task 4 — Power.** Run the calculator and read the POWER block:

```bash
python3 scripts/resilience_calc.py data/resilience.yaml
```

A UPS only has to bridge until the generator carries the load — plus a reserve for a graceful shutdown if the
generator does not start. Add the other power controls to your notes: **redundant power supplies** fed from two
PDUs/circuits (the fs01 PSU incident in lab 03-05), **surge protectors** against spikes, generator fuel contracts
and monthly load tests.

**Task 5 — Sites and platform diversity.** Read the SITES block. Hot site for the shop (RTO 2 h), a cloud pilot
light for ERP, and the intranet could wait. For each site note **environmental** risks: flood zone, distance from
the primary (far enough for regional disasters, near enough for staff and latency), power grid, cooling, physical
security. Then decide where **platform diversity** helps: a second firewall vendor at the perimeter (a single
vendor bug does not hit both), different hardware batches, two hypervisors — weighed against more skills, patching
and complexity.

**Task 6 — Business continuity and capacity.** Read the CAPACITY and PEOPLE blocks. Capacity planning covers
**technology** (nodes, licences), **infrastructure** (rack space, power, bandwidth) and **people** (only two staff
can run the DR runbook). Write three continuity actions: train a third person, enable autoscaling or add nodes
before month 6, and run a tabletop **simulation** of "primary site lost" with the business. **Parallel
processing** testing means running the recovery site in parallel with production on real input and comparing
results before trusting it — without switching users over.

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | `haproxy -c` reports a valid configuration | Command output |
| 2 | Failover test shows 0 failed requests in all phases and the four state changes | `failover_test.sh` |
| 3 | You explain detection time, retries/redispatch and `rise` from the output | Notes |
| 4 | UPS option chosen with reasoning (bridging minutes vs requirement) | Calculator output |
| 5 | Site type per service with environmental considerations | Notes |
| 6 | Three continuity/capacity actions including a people measure | Notes |

## 10. Expected Output

Real output (Ubuntu 24.04, HAProxy 2.8.30):

```text
$ haproxy -c -f configs/haproxy-lab.conf
Configuration file is valid

$ bash scripts/failover_test.sh
1 normal (web1+web2)               ok=20  failed=0   served-by: web1=10 web2=10
2 web1 process killed              ok=20  failed=0   served-by: web2=20
3 web2 health check fails -> backup ok=20  failed=0   served-by: web2=10 web3=10
4 web1 and web2 restored           ok=25  failed=0   served-by: web1=10 web2=8 web3=7
--- haproxy state changes ---
Server web_pool/web1 is DOWN, reason: Layer4 connection problem, info: "Connection refused"
Server web_pool/web2 is DOWN, reason: Layer7 wrong status, code: 503, info: "Service Unavailable"
Server web_pool/web1 is UP, reason: Layer7 check passed, code: 200
Server web_pool/web2 is UP, reason: Layer7 check passed, code: 200

$ python3 scripts/resilience_calc.py data/resilience.yaml
POWER  load 2400 W, must bridge 12 min (generator start + graceful shutdown reserve)
   UPS-3kVA-internal        9.0 min  too short
   UPS-3kVA-plus-1-EBM     22.0 min  OK
   UPS-6kVA-plus-2-EBM     52.0 min  OK

SITES  cheapest site type that meets each service RTO
   web-shop   RTO    2 h -> hot
   erp        RTO    8 h -> cloud-pilot-light
   intranet   RTO   48 h -> cloud-pilot-light

CAPACITY  nodes needed with N+1 and headroom
   month  0:    420 rps -> 4 nodes  <- add 1 node(s) or enable autoscaling
   month  3:    500 rps -> 4 nodes  <- add 1 node(s) or enable autoscaling
   month  6:    596 rps -> 5 nodes  <- add 2 node(s) or enable autoscaling
   month  9:    710 rps -> 6 nodes  <- add 3 node(s) or enable autoscaling
   month 12:    845 rps -> 6 nodes  <- add 3 node(s) or enable autoscaling

PEOPLE  only 2 people can run the DR runbook - single point of failure in staffing
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause and fix |
|---|---|---|---|---|
| T1 | Remove `check` from `server web1` | Requests fail or retry after web1 dies; stats never show DOWN | Stats page, log | No health check = the LB cannot fail over; always check |
| T2 | Set `inter 10s fall 3` | Phase 3 serves errors from the drained server for ~30 s | Count by phase | Detection time = interval × fall; tune for your RTO |
| T3 | Remove `retries 2` and `option redispatch` | Phase 2 shows failed requests | `failover_test.sh` | Without retries, in-flight requests to a dead server fail until detection |
| T4 | Remove `backup` from web3-dr | DR server takes a third of normal traffic | served-by counts | Backup servers only serve when all active members are down |
| T5 | Health check URL `/` instead of `/health` | Drained server still gets traffic | Phase 3 | The health endpoint must reflect real service health (and maintenance state) |

## 12. Final Solution

HAProxy with health checks, retries, redispatch and a backup server gives seamless failover for server faults; the
next steps are a second load balancer (VRRP pair), a 3 kVA UPS with one external battery module plus generator,
RPS on two circuits, a hot site for the shop, pilot-light cloud recovery for ERP, autoscaling or two more nodes
before month 6, and a third trained person for the DR runbook.

## 13. Lessons Learned

- Redundancy only counts if failover is tested; measure what users see.
- Detection time and retry behaviour decide how many requests fail during a failover.
- Site choice is an RTO-versus-cost decision; environmental risks can make a cheap site useless.
- Capacity and continuity include people, not just servers.

## 14. Cleanup and Reset

`failover_test.sh` stops its own processes and deletes its temporary directory on exit. If you started HAProxy or
backends by hand: `pkill -f backend.py; pkill -f haproxy-lab.conf`.
