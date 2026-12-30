# Lab 03-11 — High-Availability Failover Drill: Replication Modes, Measured RTO/RPO, Capacity and Site Separation

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-03-11-ha-failover-measured-rto-rpo` |
| Track / Module | Security — CompTIA Security+ — [03 Security Architecture](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | Any Linux VM (VirtualBox, Hyper-V, VMware Workstation) or a physical Linux host |
| Requirements | Ubuntu 24.04 (free) with Python 3.10+ and PyYAML (SQLite is part of Python) |
| Exam mapping | CompTIA Security+ SY0-801 — 3.4 (3.4.a–3.4.j) |
| Validation status | `dr_sim.py` was executed on Ubuntu 24.04 (Python 3.13) with the faulty and both corrected configurations while writing the lab; outputs in section 10 are real. Measured values vary by up to one replication or probe interval between runs |

## 1. Objective

- Run a **failover test** of an order service from a primary to a replica and **measure RTO and RPO** instead of
  assuming them (3.4.f, 3.4.j).
- Compare **asynchronous and synchronous replication** (storage) and explain why replication is not a **backup**
  (3.4.d, 3.4.e).
- Relate detection and promotion time to **high availability** design and **clustering** (3.4.c).
- Check **capacity planning** of the recovery side and **site** separation (hot site in another location,
  environmental risk) (3.4.a, 3.4.i).
- Discuss **platform diversity**, **disaster recovery** and **business continuity** decisions from the drill
  results (3.4.b, 3.4.g, 3.4.h).
- Find five injected faults in a DR configuration (answer key in section 12).

## 2. Scenario

The order service must meet RTO 5 s and RPO 10 orders (the business impact analysis says lost orders are worse than
a short pause). The last DR drill "failed somehow", and the configuration `configs/dr-v1.yaml` has not changed
since. Re-run the drill, diagnose every miss, and propose and test a corrected configuration.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| DR01 | Ubuntu 24.04 VM or host | Runs the drill (writer, replicator, monitor threads; two SQLite databases as sites) | Yes |

## 4. Topology

```mermaid
flowchart LR
    C["Customers<br/>20 orders/s"] --> S["Order service"]
    S -- "writes" --> P["Primary DB<br/>site A"]
    P -- "async: copy every N s<br/>sync: every order" --> R["Replica DB<br/>site B"]
    M["Monitor<br/>probe every 1 s"] -- "health" --> P
    M -- "after threshold: promote (promote_s)" --> R
    S -. "after failover" .-> R
```

## 5. IP Addressing Table

| Component | Address | Notes |
|---|---|---|
| Primary site | `<workdir>/<sites.primary>/orders.db` | Directory path stands for a site and rack |
| Replica site | `<workdir>/<sites.replica>/orders.db` | First path element = location (used for the site check) |

In a VM build, primary and replica would be two database servers, for example 10.0.100.51 (site A) and
10.20.100.51 (site B) connected over a WAN link.

## 6. VLAN Table

Not applicable — single host simulation.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/dr-v1.yaml](configs/dr-v1.yaml) | Current DR configuration (five faults) |
| [scripts/dr_sim.py](scripts/dr_sim.py) | Failover drill with measured RTO, RPO, rejected orders, capacity and site checks |

Configuration keys: `targets` (rto_s, rpo_orders), `load.orders_per_s`, `sites` (primary, replica),
`replication` (mode async/sync, interval_s), `failover` (health_interval_s, fail_threshold, promote_s),
`capacity.replica_orders_per_s`, `drill` (fail_at_s, observe_s).

## 8. Implementation Steps

**Task 1 — Predict, then measure.** From `configs/dr-v1.yaml` predict RTO (≈ threshold × probe interval +
promotion) and worst-case RPO (≈ replication interval × order rate). Then run the drill (20 s):

```bash
sudo apt-get install -y python3-yaml
python3 scripts/dr_sim.py configs/dr-v1.yaml ~/dr
```

**Task 2 — Diagnose.** For every MISS, SHORTFALL or SAME SITE line write the root cause and the parameter
responsible. Separate *detection* time (probes) from *recovery* time (promotion) — both are part of RTO.

**Task 3 — Fix and re-test.** Copy the file to `~/dr-v2.yaml` and change it until all checks pass. Try async with
a 1 s interval first and observe that RPO still misses at 20 orders/s; then try synchronous replication. Record
the cost of each option: sync replication adds a WAN round trip to every write (latency, throughput) and needs a
reliable link; aggressive failure thresholds risk false failovers (split brain in real clusters needs quorum or a
witness).

**Task 4 — Replication is not backup.** Explain what happens on the replica, in sync mode, when an operator runs
`DELETE FROM orders` on the primary (it is replicated immediately). Which control from lab 03-05 recovers from
that? (Point-in-time backups/snapshots that are immutable and separate.)

**Task 5 — Architecture decisions.** Using the drill, answer briefly:

- **Sites (3.4.a):** is dc-frankfurt a hot site? What environmental risks must differ between the sites (flood
  plain, power grid, distance)?
- **Platform diversity (3.4.b):** should the replica run on a different hypervisor or database version? Weigh a
  shared bug/vulnerability against double patching and skills.
- **Capacity (3.4.i):** what replica capacity is needed for normal load plus the post-outage backlog? People: who
  can run the promotion at 03:00?
- **Testing (3.4.f):** this drill is a failover test; name what a tabletop *simulation* and a *parallel
  processing* test would add.
- **DR vs BC (3.4.g, 3.4.h):** DR restores the IT service; BC keeps the business running meanwhile — what does the
  shop do if both sites fail (manual order capture, status page, customer communication)?

## 9. Verification

| # | Success criterion | Measure |
|---|---|---|
| 1 | Prediction for v1 within one interval of the measured RTO and RPO | Notes vs section 10 |
| 2 | Five faults identified with the responsible parameter | Notes |
| 3 | Corrected configuration: RTO ≤ 5 s, RPO ≤ 10 orders, capacity OK, separate sites | `dr_sim.py ~/dr-v2.yaml` |
| 4 | Written trade-off of sync vs async replication and of failure-threshold tuning | Notes |
| 5 | Five architecture answers (sites, diversity, capacity, testing, DR vs BC) | Notes |

## 10. Expected Output

Real output (Ubuntu 24.04, Python 3.13):

```text
$ python3 scripts/dr_sim.py configs/dr-v1.yaml ~/dr
replication async every 6 s; failover after 5 x 1 s probes + 2 s promotion
orders acknowledged on primary before failure: 160
measured RTO: 6.0 s          target 5 s   MISS
measured RPO: 40 order(s) lost  target 10   MISS
orders rejected during outage/after failover: 215
replica capacity 8/s for load 20/s   SHORTFALL
sites: dc-berlin/rack4 / dc-berlin/rack9   SAME SITE - not DR

$ python3 scripts/dr_sim.py ~/dr-v2-async1s.yaml ~/dr        # async every 1 s, other fixes applied
replication async every 1 s; failover after 2 x 1 s probes + 2 s promotion
orders acknowledged on primary before failure: 160
measured RTO: 3.0 s          target 5 s   OK
measured RPO: 20 order(s) lost  target 10   MISS
orders rejected during outage/after failover: 60
replica capacity 25/s for load 20/s   OK
sites: dc-berlin/rack4 / dc-frankfurt/rack2   separate

$ python3 scripts/dr_sim.py ~/dr-v2.yaml ~/dr                # synchronous replication, other fixes applied
replication sync; failover after 2 x 1 s probes + 2 s promotion
orders acknowledged on primary before failure: 160
measured RTO: 3.0 s          target 5 s   OK
measured RPO: 0 order(s) lost  target 10   OK
orders rejected during outage/after failover: 60
replica capacity 25/s for load 20/s   OK
sites: dc-berlin/rack4 / dc-frankfurt/rack2   separate
```

The 60 rejected orders in the corrected runs are the orders that arrived during the 3 s outage — the RTO made
visible to customers.

## 11. Troubleshooting Scenarios

| # | Symptom in the v1 drill | Hint |
|---|---|---|
| F1 | RPO 40 orders (target 10) | How many orders arrive between two replication runs? |
| F2 | RTO 6 s (target 5) | How long until the monitor declares the primary dead? |
| F3 | Many orders rejected after failover | Can the replica handle the full load? |
| F4 | SAME SITE | What happens to both racks in a building fire or regional power cut? |
| F5 | (Hidden until you fix F1 with a shorter async interval) RPO still missed | What replication mode gives RPO 0 — and at what cost? |
| T6 | `measured RTO: not restored` | `observe_s` too short for the failover settings; increase it |
| T7 | `database is locked` errors | Another drill is still running on the same work directory |

## 12. Final Solution

| Fault | Parameter (v1) | Fix (v2) | Effect |
|---|---|---|---|
| F1 | `replication.interval_s: 6` | Synchronous replication (`mode: sync`) | RPO 40 → 0 |
| F2 | `failover.fail_threshold: 5` | `2` (with quorum/witness in a real cluster to avoid false failovers) | RTO 6 s → 3 s |
| F3 | `capacity.replica_orders_per_s: 8` | `25` (load 20/s plus backlog headroom) | No capacity shortfall |
| F4 | `sites.replica: dc-berlin/rack9` | `dc-frankfurt/rack2` | Real DR site |
| F5 | Async replication cannot meet RPO 10 at 20 orders/s unless the interval is ≤ 0.5 s | Sync, or a cheaper RPO agreed with the business | Explicit trade-off |

Corrected file used for the final run:

```yaml
targets: {rto_s: 5, rpo_orders: 10}
load: {orders_per_s: 20}
sites:
  primary: dc-berlin/rack4
  replica: dc-frankfurt/rack2
replication: {mode: sync}
failover: {health_interval_s: 1, fail_threshold: 2, promote_s: 2}
capacity: {replica_orders_per_s: 25}
drill: {fail_at_s: 8, observe_s: 12}
```

## 13. Lessons Learned

- RTO = detection + decision + recovery; RPO = what replication or backups had not yet copied.
- Only a drill turns targets into measured facts; repeat it after every architecture change.
- The recovery side needs capacity for full load, in a different site, run by trained people.
- Replication protects availability, not against deletion or ransomware — keep separate backups.

## 14. Cleanup and Reset

```bash
rm -rf ~/dr ~/dr-v2*.yaml
```
