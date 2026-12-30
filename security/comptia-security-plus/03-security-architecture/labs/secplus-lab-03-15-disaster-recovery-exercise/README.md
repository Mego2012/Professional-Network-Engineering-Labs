# Lab 03-15 — Disaster Recovery Exercise: Multi-Fault Plan Review, Backup Verification and Injects

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-03-15-disaster-recovery-exercise` |
| Track / Module | Security — CompTIA Security+ — [03 Security Architecture](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Any Linux VM (VirtualBox, Hyper-V, VMware Workstation) or a physical Linux host |
| Requirements | Ubuntu 24.04 (free) with Python 3.10+ and PyYAML, coreutils (`sha256sum`) |
| Exam mapping | CompTIA Security+ SY0-801 — 3.4 (3.4.a–3.4.j) |
| Validation status | `dr_plan.py` (plan v3, corrected plans and injects) and `make_backup_set.sh` with `sha256sum -c` were executed on Ubuntu 24.04 (Python 3.13) while writing the lab; outputs in section 10 are real. The tabletop injects and model answers are the author's |

## 1. Objective

- Run a disaster recovery **simulation** (tabletop with injects) combined with real verification steps (3.4.f,
  3.4.g).
- Compute **RTO** from the runbook's critical path and **RPO** from the newest *usable* data source; relate both
  to **MTTR** and planning assumptions (3.4.j).
- Find faults across the whole recovery chain: **backups** (verification, scope, key location, immutability),
  **storage** replication, **redundancy** (capacity, **UPS/generator**), **sites** (warm vs hot, environmental),
  **platform diversity**, **capacity planning** for people and technology, and **business continuity**
  (3.4.a–3.4.e, 3.4.h, 3.4.i).
- Revise the plan until it meets RTO 4 h and RPO 1 h **under the injects**, and present the decisions.

## 2. Scenario

At 09:00 UTC on 14 December 2026 (exercise time) a fire destroys Corp Example's Berlin server room. The DR plan v3
(`plans/dr-plan-v3.yaml`) promises recovery of the shop in Frankfurt within 4 hours with at most 1 hour of data
loss. You facilitate the exercise: evaluate the plan, play the injects, verify the backup set that is actually at
the DR site, and deliver a corrected plan.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| EX01 | Ubuntu 24.04 VM or host | Plan evaluation and backup verification | Yes |

## 4. Topology

```mermaid
flowchart LR
    subgraph BER["Berlin (lost)"]
      P["Primary DB + app"]
      K["Backup decryption key (v3!)"]
    end
    subgraph FRA["Frankfurt (warm DR site)"]
      R["DB replica (async, lag unmonitored)"]
      N["Nightly backup set"]
      A["2 app nodes"]
    end
    subgraph LEI["Leipzig vault"]
      T["Weekly offline tape + key"]
    end
    P -- "async replication" --> R
    P -- "nightly" --> N
    P -- "weekly" --> T
    DNS["DNS (TTL 24 h in v3)"] --> A
```

## 5. IP Addressing Table

| Site | Network | Notes |
|---|---|---|
| Berlin | 10.10.0.0/16 | Primary (lost in the scenario) |
| Frankfurt | 10.20.0.0/16 | Warm DR site |
| Leipzig vault | — | Offline media only |
| Public service | shop.example.com → 203.0.113.80 (Berlin) / 203.0.113.180 (Frankfurt) | DNS failover |

## 6. VLAN Table

Not applicable — exercise and analysis on one host.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [plans/dr-plan-v3.yaml](plans/dr-plan-v3.yaml) | DR plan as written: targets, site, data sources, runbook with dependencies, capacity, power, people |
| [scripts/dr_plan.py](scripts/dr_plan.py) | Critical-path RTO, usable-source RPO, capacity, power, people; `--unavailable` for injects |
| [scripts/make_backup_set.sh](scripts/make_backup_set.sh) | Creates the nightly backup set found at the DR site (with injected damage) |

## 8. Implementation Steps

**Task 1 — Evaluate plan v3.**

```bash
sudo apt-get install -y python3-yaml
python3 scripts/dr_plan.py plans/dr-plan-v3.yaml
```

List every MISS, GAP, SHORTFALL and `!` line and find the cause in the YAML. Note that the tool does not catch
everything: read `key_location` for every backup yourself.

**Task 2 — Verify the backup that is really there.**

```bash
bash scripts/make_backup_set.sh ~/nightly
cd ~/nightly && sha256sum -c SHA256SUMS
```

Two separate failures: a corrupted file (integrity) and a missing table (**scope** — the backup job skipped it and
nobody noticed). Either alone makes the nightly backup unusable for a consistent restore.

**Task 3 — Play the injects** (facilitator reads one at a time; participants answer before the next):

| # | Time | Inject | Question |
|---|---|---|---|
| I1 | 09:20 | The Frankfurt replica contains the same encrypted rows as production — ransomware ran before the fire alarm | Which sources are still usable? |
| I2 | 09:45 | The nightly backup fails verification (Task 2) | What is the RPO now? |
| I3 | 10:00 | The DR hypervisor is a different version; two app VM templates fail to import | What does platform diversity cost here, and how is it tested in advance? |
| I4 | 10:30 | Lena, the only trained person, is unreachable | Who runs the runbook? |
| I5 | 11:00 | Grid power flickers in Frankfurt; UPS 6 min, generator needs 10 min | What happens to the DR site? |
| I6 | 12:30 | DNS switched, but customers still reach the dead Berlin address | Why, and how long? |
| I7 | 13:00 | Business asks how to take orders until the shop is back | Business continuity measures? |

Evaluate I1 and I2 with the tool:

```bash
python3 scripts/dr_plan.py <your-plan>.yaml --unavailable db-replica-frankfurt,nightly-backup
```

**Task 4 — Revise the plan.** Create `~/dr-plan-v5.yaml` that meets both targets *with* I1 and I2 applied, has no
GAP/SHORTFALL/SPOF lines, and makes the smoke test depend on the data restore. Decide whether Frankfurt must become
a hot site or whether a warm site with these fixes meets the targets (cost argument).

**Task 5 — Report.** One page: measured findings, inject answers, the corrected plan's RTO/RPO, residual risks,
and the next test (failover test, parallel run).

## 9. Verification

| # | Success criterion | Measure |
|---|---|---|
| 1 | Plan v3 findings: RTO 25.75 h, RPO miss, capacity shortfall, power gap, single trained person, smoke test before restore, nightly key in Berlin | `dr_plan.py` + own reading |
| 2 | Backup verification shows 1 corrupted and 1 missing file; consequence explained | `sha256sum -c` |
| 3 | Revised plan: `RTO … OK`, `RPO … OK` with `--unavailable db-replica-frankfurt,nightly-backup`, and CAP/PWR/PPL OK | `dr_plan.py` |
| 4 | All seven injects answered with an action and an owner | Report |
| 5 | Business continuity measures for I7 (manual process, communication) documented | Report |

## 10. Expected Output

Real output (Ubuntu 24.04, Python 3.13):

```text
$ python3 scripts/dr_plan.py plans/dr-plan-v3.yaml
RTO  critical path: declare-disaster -> start-app-servers -> smoke-test -> switch-dns -> dns-propagation
     25.75 h vs target 4 h   MISS
RPO  newest usable source: db-replica-frankfurt -> 2 h vs target 1 h   MISS
CAP  DR capacity 500 rps vs peak 600 rps   SHORTFALL
PWR  UPS 6 min vs generator start 10 min   GAP
PPL  trained staff: 1   SINGLE POINT OF FAILURE
SITE frankfurt (warm): different flood zone and grid, 545 km away
  ! dependency: 'smoke-test' does not wait for the data restore
  ! db-replica-frankfurt: replication lag 2.0 h unmonitored - RPO target already broken
  ! nightly-backup: never verified - cannot be relied on

$ bash scripts/make_backup_set.sh ~/nightly && cd ~/nightly && sha256sum -c SHA256SUMS
db-customers.csv: OK
sha256sum: db-inventory.csv: No such file or directory
db-inventory.csv: FAILED open or read
db-orders.csv: FAILED
db-payments.csv: OK
sha256sum: WARNING: 1 listed file could not be read
sha256sum: WARNING: 1 computed checksum did NOT match

$ python3 scripts/dr_plan.py ~/dr-plan-v4.yaml --unavailable db-replica-frankfurt,nightly-backup   # first fix attempt
RTO  critical path: declare-disaster -> retrieve-keys -> restore-database -> smoke-test -> switch-dns -> dns-propagation
     3.35 h vs target 4 h   OK
RPO  newest usable source: weekly-offline-tape -> 120 h vs target 1 h   MISS
CAP  DR capacity 750 rps vs peak 600 rps   OK
PWR  UPS 15 min vs generator start 10 min   OK
PPL  trained staff: 3   OK
SITE frankfurt (warm): different flood zone and grid, 545 km away
  ! db-replica-frankfurt: unavailable (exercise inject)
  ! nightly-backup: unavailable (exercise inject)

$ python3 scripts/dr_plan.py ~/dr-plan-v5.yaml --unavailable db-replica-frankfurt,nightly-backup   # final plan
RTO  critical path: declare-disaster -> retrieve-keys -> restore-database -> smoke-test -> switch-dns -> dns-propagation
     3.35 h vs target 4 h   OK
RPO  newest usable source: hourly-immutable-snapshots -> 0.75 h vs target 1 h   OK
CAP  DR capacity 750 rps vs peak 600 rps   OK
PWR  UPS 15 min vs generator start 10 min   OK
PPL  trained staff: 3   OK
SITE frankfurt (warm): different flood zone and grid, 545 km away
  ! db-replica-frankfurt: unavailable (exercise inject)
  ! nightly-backup: unavailable (exercise inject)
```

## 11. Troubleshooting Scenarios

| # | Problem | Approach |
|---|---|---|
| T1 | RTO looks fine on paper but the critical path ignores a step | Check `after:` dependencies; the slowest chain decides |
| T2 | RPO computed from the newest backup, not the newest *usable* one | Usable = verified, complete scope, key available at the DR site, not affected by the incident |
| T3 | DNS step takes "15 minutes" in the plan | Propagation is bounded by the record's TTL set *before* the disaster; lower it in advance |
| T4 | Plan passes only because the replica is counted | Replication copies corruption and ransomware; plan for its loss (I1) |
| T5 | `sha256sum -c` reports OK for files that were never backed up | The manifest must be generated from the source inventory, not from what the job produced |

## 12. Final Solution

Faults in plan v3 and fixes:

| # | Fault | 3.4 bullet | Fix |
|---|---|---|---|
| 1 | DNS TTL 24 h → RTO 25.75 h | Recovery metrics (3.4.j), DR (3.4.g) | TTL 300 s set permanently; propagation 0.1 h |
| 2 | Smoke test does not wait for the database restore | Testing (3.4.f) | `smoke-test after: [start-app-servers, restore-database]` |
| 3 | Replica lag 2 h unmonitored; replica also copies ransomware | Storage/replication (3.4.d) | Monitor lag with alert (≤ 15 min); never the only source |
| 4 | Nightly backup never verified; corrupted and incomplete (scope) | Backups: restoration testing, scope (3.4.e) | Automated restore tests; manifest from source inventory |
| 5 | Backup key only in Berlin | Backups, DR (3.4.e, 3.4.g) | Key escrow at the DR site and the vault |
| 6 | No immutable backup newer than 120 h | Backups: immutability, retention (3.4.e) | Hourly immutable snapshots in Frankfurt (object lock), retained 7 days |
| 7 | DR capacity 500 rps < peak 600 rps | Capacity planning (3.4.i), redundancy (3.4.c) | 3 nodes (750 rps) or autoscaling in the DR site |
| 8 | UPS 6 min < generator start 10 min | Power (3.4.c) | Larger battery (≥ 15 min) and monthly generator tests |
| 9 | One trained person | Capacity planning — people (3.4.i), BC (3.4.h) | Three trained staff, runbook rehearsals |
| 10 | Untested platform differences between sites | Platform diversity (3.4.b), testing (3.4.f) | Quarterly import/boot test of templates at the DR site, or deliberately identical platforms |
| 11 | No business continuity procedure | BC (3.4.h) | Manual order capture, status page, customer service script, supplier notification |

Warm vs hot (3.4.a): with fixes 1–9 the warm site meets RTO 3.35 h; a hot site (active-active) would cut RTO to
minutes at a much higher running cost — a business decision. Environmental separation (different flood zone and
grid, 545 km) is adequate. Final plan (v5) additions compared with v3:

```yaml
data_sources:
  - {name: db-replica-frankfurt, kind: async replication, lag_hours: 0.25, monitored: true}
  - {name: nightly-backup, kind: backup, age_hours: 8, verified: true, location: frankfurt, key_location: frankfurt}
  - {name: hourly-immutable-snapshots, kind: backup, age_hours: 0.75, verified: true, location: frankfurt, key_location: frankfurt}
  - {name: weekly-offline-tape, kind: backup, age_hours: 120, verified: true, location: vault-leipzig, key_location: vault-leipzig}
runbook:   # only changed steps
  - {step: smoke-test, hours: 0.5, after: [start-app-servers, restore-database]}
  - {step: dns-propagation, hours: 0.1, after: [switch-dns]}
capacity: {peak_load_rps: 600, dr_nodes: 3, rps_per_node: 250}
power: {dr_load_kw: 18, ups_runtime_min: 15, generator_start_min: 10}
people: {runbook_trained: [lena, amira, tomas]}
```

## 13. Lessons Learned

- RTO comes from the slowest dependency chain — often something outside IT's runbook such as DNS TTL.
- RPO comes from the newest data that is *verified, complete, decryptable and unaffected* — not from the backup
  schedule.
- Exercises with injects reveal people, power and platform gaps that technical tests miss.
- Business continuity keeps the business running while DR restores IT; both need owners and rehearsal.

## 14. Cleanup and Reset

```bash
rm -rf ~/nightly ~/dr-plan-v*.yaml
```
