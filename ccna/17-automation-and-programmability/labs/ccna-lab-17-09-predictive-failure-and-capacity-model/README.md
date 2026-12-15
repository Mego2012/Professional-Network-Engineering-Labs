# Lab 17-09 — Predictive AI for Operations: Train, Evaluate and Act on a Link-Failure Model and a Capacity Forecast

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-17-09-predictive-failure-and-capacity-model` |
| Track / Module | CCNA — [17 Automation and Programmability](../../README.md) |
| Level | 2 Intermediate — supervised model with features, evaluation, tuning and a proactive network action |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Any computer with Python (Tasks 1–6); CML, GNS3, EVE-NG with 2 × IOSv for Task 7 |
| Requirements | Python 3.10+, PyYAML, pytest (free); optional scikit-learn; Cisco IOSv 15.9 for Task 7; **no AI service or API key** |
| Exam mapping | CCNA 200-301 v1.1 — 6.4 |
| Validation status | Static review — scripts checked with `ruff` and offline `pytest`, offline commands run on the synthetic data; not executed against IOSv |

## 1. Objective

- Build a **supervised** predictive model: from labelled history (which links failed and when), learn which daily
  measurements announce a failure in the next two days.
- Prepare data correctly: feature selection, **standardisation**, a **time-based train/test split** (no peeking into the future)
  and **class imbalance** (failures are rare).
- Evaluate with a confusion matrix, precision and recall, choose an alert **threshold**, and compare with the CRC alarm rule
  used today.
- Read the learned **weights** and explain what the model relies on — and why weights are not proof of cause.
- **Forecast capacity** with a least-squares trend and check the forecast against held-out days.
- Turn a prediction into a **proactive action** on IOSv: shift traffic off the link predicted to fail before it fails.

## 2. Scenario

A service provider operates 20 fibre WAN links. Five failed during the last month; each failure took a branch offline until
the backup link took over, after a noticeable outage. The NOC's CRC alarm (> 30 errors per hour) fires constantly on one noisy
but healthy link and is ignored. The operations manager asks two questions:

1. Can we predict a failure **two days ahead** with few false alarms, so a technician can replace the optic in a maintenance
   window and traffic can be moved beforehand?
2. Which links will reach **80 % utilisation** first, so upgrades are ordered in time?

The lab's R1–R2 pair is one of the 20 links: R1 Gi0/1 is **LINK-07** (primary), R1 Gi0/2 is **LINK-08** (backup).

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| AUTO1 | Analysis workstation | Ubuntu 22.04 (or any OS) with Python 3.10+, `PyYAML`, `pytest`; optional `scikit-learn` | 1 |
| R1 | HQ router (LINK-07 / LINK-08 A-end) | Cisco IOSv 15.9 | 1 (Task 7) |
| R2 | DC router | Cisco IOSv 15.9 | 1 (Task 7) |
| MGMT-SW | Management LAN | Unmanaged switch | 1 (Task 7) |

> **Requirements and licensing:** Tasks 1–6 run on any computer with Python. The model is written in plain Python so every
> step is visible; scikit-learn (free) is an optional cross-check. Task 7 needs IOSv (CML reference image; CML-Free
> substitutes IOL-XE with identical OSPF commands). The data set is synthetic and seeded — no customer data and no AI service.

## 4. Topology

```mermaid
flowchart LR
    AUTO1["AUTO1 10.0.99.100<br/>predict.py"] --- SW["MGMT-SW 10.0.99.0/24"]
    SW ---|"Gi0/0 10.0.99.51"| R1["R1 IOSv<br/>Lo10 10.0.10.1/24 (HQ)"]
    SW ---|"Gi0/0 10.0.99.52"| R2["R2 IOSv<br/>Lo10 10.0.20.1/24 (DC)"]
    R1 ---|"LINK-07 primary<br/>Gi0/1 10.255.12.1/30 — 10.255.12.2/30"| R2
    R1 ---|"LINK-08 backup, OSPF cost 100<br/>Gi0/2 10.255.21.1/30 — 10.255.21.2/30"| R2
```

```mermaid
flowchart LR
    G["fleet.csv<br/>20 links x 30 days"] --> S["time split<br/>train d1-20 · test d21-30"]
    S --> N["standardise<br/>(fit on train only)"] --> L["logistic regression<br/>gradient descent"]
    L --> E["confusion matrix<br/>threshold sweep"] --> A["alerts<br/>LINK-07 day 23"] --> O["R1/R2: ip ospf cost 1000<br/>traffic moves to LINK-08"]
    G --> F["least-squares trend<br/>days to 80 %"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.99.51/24 | Management |
| R1 | GigabitEthernet0/1 | 10.255.12.1/30 | LINK-07 primary |
| R1 | GigabitEthernet0/2 | 10.255.21.1/30 | LINK-08 backup (OSPF cost 100) |
| R1 | Loopback0 / Loopback10 | 10.0.0.1/32 / 10.0.10.1/24 | Router ID / simulated HQ LAN |
| R2 | GigabitEthernet0/0 | 10.0.99.52/24 | Management |
| R2 | GigabitEthernet0/1 | 10.255.12.2/30 | LINK-07 primary |
| R2 | GigabitEthernet0/2 | 10.255.21.2/30 | LINK-08 backup (OSPF cost 100) |
| R2 | Loopback0 / Loopback10 | 10.0.0.2/32 / 10.0.20.1/24 | Router ID / simulated DC LAN |
| AUTO1 | ens3 | 10.0.99.100/24 | Analysis workstation |

## 6. VLAN Table

Not applicable — routed links and an unmanaged management segment; no VLANs.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg), [configs/final/R2.cfg](configs/final/R2.cfg) | Dual-link OSPF routers (before the proactive action of Task 7) |
| [scripts/fleet_ml.py](scripts/fleet_ml.py) | Data generator, scaler, logistic regression, metrics, least-squares forecast |
| [scripts/predict.py](scripts/predict.py) | CLI: `generate`, `train`, `evaluate`, `sweep`, `alerts`, `forecast`, `sklearn` |
| [data/links.yaml](data/links.yaml) | Maps dataset links to lab interfaces |
| [tests/test_fleet_ml.py](tests/test_fleet_ml.py) | Offline tests |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Explore the data.**

```bash
python3 -m venv .venv && . .venv/bin/activate && pip install PyYAML pytest
python3 -m pytest -q tests                      # 5 passed
python3 scripts/predict.py generate
head -4 data/fleet.csv
grep -c ',1$' data/fleet.csv                    # 15 positive link-days out of 557
grep '^LINK-07' data/fleet.csv | tail -6
```

Features per link per day: `p95_util` (95th-percentile utilisation), `crc_per_hour`, `crc_trend_3d` (change over three days),
`rx_dbm` (optical receive power), `rx_drop_3d` (dB lost over three days), `temp_c` (transceiver temperature). `label` = 1 when
the link fails within the next two days. Look at LINK-07's last days: what changes before it disappears from the data?

**Task 2 — Split by time and train.**

```bash
python3 scripts/predict.py train
```

Training uses days 1–20 only (9 positive link-days out of 392); the test set is days 21–30. A random split would put day 24
of a failing link in training and day 25 in testing — the model would "remember" the failure instead of predicting it.
The scaler (mean and standard deviation per feature) is also fitted on training data only. Write down the learned weights and
answer: which features does the model use most? Why does `p95_util` get almost no weight?

**Task 3 — Evaluate against today's alarm rule.**

```bash
python3 scripts/predict.py evaluate --threshold 0.5
python3 scripts/predict.py sweep
```

| Detector | TP | FP | FN | Precision | Recall |
|---|---|---|---|---|---|
| Model, threshold 0.5 | | | | | |
| CRC rule > 30/hour | | | | | |
| Model, your threshold | | | | | |

Choose a threshold for production with a written reason (a missed failure costs an outage; a false alarm costs a technician
visit). Note that some "false positives" are alerts on the day *before* the two-day label window — check them with
`alerts`: is that a model error or an early warning?

**Task 4 — Feature and imbalance experiments.**

```bash
python3 scripts/predict.py train --features p95_util,temp_c && python3 scripts/predict.py evaluate
python3 scripts/predict.py train --no-weighting && python3 scripts/predict.py evaluate
python3 scripts/predict.py train                                     # back to the full model
```

With only utilisation and temperature, precision collapses: the model is only as good as its features (domain knowledge
chooses them). `--no-weighting` trains without compensating for the 1:40 class ratio; compare results and explain why the
weighting exists even though it does not change the outcome much on this data set. Then check LINK-09 (constant 40 CRC/hour,
never fails): `python3 scripts/predict.py alerts --threshold 0.5 | grep LINK-09` returns nothing — the model learned that a
*rising* error count matters, not a high one.

**Task 5 (optional) — Cross-check with scikit-learn.**

```bash
pip install scikit-learn && python3 scripts/predict.py sklearn
```

Compare the confusion matrix with Task 3. Same algorithm, same split: results should be close. Libraries make models easy to
train; they do not choose features, splits or thresholds for you.

**Task 6 — Capacity forecast.**

```bash
python3 scripts/predict.py forecast --limit 80
awk -F, '$1=="LINK-06" && $2>=24 {print $2, $3}' data/fleet.csv
```

Each forecast fits `util = slope × day + intercept` on days 1–23 and reports the mean absolute error (MAE) on days 24–30.
Check the first forecast against the real values printed by `awk`: did LINK-06 cross 80 % on the predicted day? Which links
need an upgrade order this month if delivery takes 30 days? Why is a straight line a reasonable model here but not for
utilisation with a sudden new customer?

**Task 7 — Act on the prediction in the network.** `python3 scripts/predict.py alerts --threshold 0.8` warns about LINK-07
(R1 Gi0/1) on day 23 — three days before it failed. Build R1 and R2 from `configs/final`, then:

```text
R1# show ip route 10.0.20.0
R1# traceroute 10.0.20.1 source Loopback10 numeric
```

Traffic uses LINK-07 (next hop 10.255.12.2). Move it proactively, on both ends so the return path moves too:

```text
R1(config)# interface GigabitEthernet0/1
R1(config-if)# ip ospf cost 1000
R2(config)# interface GigabitEthernet0/1
R2(config-if)# ip ospf cost 1000
R1# show ip ospf interface brief
R1# show ip route 10.0.20.0
R1# traceroute 10.0.20.1 source Loopback10 numeric
```

Next hop is now 10.255.21.2 via Gi0/2 (LINK-08) while LINK-07 stays up as a backup. Simulate the failure the model predicted
(`R1(config)# interface GigabitEthernet0/1` → `shutdown`) and confirm that nothing changes for traffic. After the "optic
replacement" (`no shutdown`), remove the cost (`no ip ospf cost 1000` on both ends) and confirm traffic returns to LINK-07.

## 9. Verification

| # | Check | Proves |
|---|---|---|
| 1 | `python3 -m pytest -q tests` → `5 passed` | Data split, model, baseline comparison and forecast behave as described |
| 2 | `train` → CRC features have the largest weights | The model learned the degradation signal |
| 3 | `evaluate --threshold 0.5` → model recall 1.0, precision 0.75; CRC rule precision ≈ 0.27 | Model beats the static rule on unseen days |
| 4 | `sweep` table with your chosen threshold | Threshold is a documented trade-off |
| 5 | `--features p95_util,temp_c` → precision < 0.2 | Feature choice decides model quality |
| 6 | `alerts` shows no LINK-09 | Noisy-but-healthy link is not flagged |
| 7 | `forecast` vs real values for LINK-06 | Forecast checked on held-out days |
| 8 | R1 `show ip route 10.0.20.0` before/after cost change → next hop 10.255.12.2 → 10.255.21.2 | Proactive action moved traffic |
| 9 | Gi0/1 shut after the move → traceroute unchanged | The predicted failure no longer affects users |

## 10. Expected Output

Representative output (the data is seeded, so numbers should match closely).

```text
$ python3 scripts/predict.py train
trained on 392 link-days (9 positive), days 1-20
  crc_per_hour  +1.07
  crc_trend_3d  +0.82
  temp_c        +0.34
  rx_drop_3d    -0.29
  rx_dbm        -0.13
  p95_util      +0.03

$ python3 scripts/predict.py evaluate
detector                        TP   FP   FN  precision  recall
model p >= 0.5                   6    2    0       0.75     1.0
rule CRC/hour > 30               6   16    0      0.273     1.0

$ python3 scripts/predict.py alerts --threshold 0.8
day 23  LINK-07  p=0.80  crc/h=154  rx=-7.16 dBm  <- R1 GigabitEthernet0/1 (primary WAN 10.255.12.0/30)
day 24  LINK-07  p=0.98  crc/h=222  rx=-7.52 dBm  <- R1 GigabitEthernet0/1 (primary WAN 10.255.12.0/30)
...
day 27  LINK-18  p=0.98  crc/h=221  rx=-6.4 dBm

$ python3 scripts/predict.py forecast
link       pp/day  test MAE   reaches 80 % on day
LINK-06      0.89      1.97                  25.1
LINK-04     1.116       1.6                  26.1
LINK-01     0.901      2.91                  32.1
```

```text
R1# show ip route 10.0.20.0
Routing entry for 10.0.20.0/24
  Known via "ospf 1", distance 110, metric 1001, type intra area
  Last update from 10.255.21.2 on GigabitEthernet0/2, 00:00:41 ago
  Routing Descriptor Blocks:
  * 10.255.21.2, from 10.0.0.2, 00:00:41 ago, via GigabitEthernet0/2
      Route metric is 101, traffic share count is 1
```

(Exact metric values depend on the reference bandwidth; what matters is the next hop and interface.)

## 11. Troubleshooting Scenarios

**Fault A — Perfect scores that are too good to be true**

- *Break it:* in `predict.py` replace `train, test = time_split(rows)` with `train = test = rows`.
- *Symptoms:* precision and recall near 1.0 at almost any threshold.
- *Root cause:* the model is evaluated on the data it learned from — **leakage**; it says nothing about the future.
- *Fix:* restore the time-based split. Always test on data the model has never seen, and for time series, on *later* data.

**Fault B — The model never alerts**

- *Break it:* `python3 scripts/predict.py train --no-weighting` with `--features p95_util,temp_c,rx_dbm`, then `sweep`.
- *Symptoms:* at threshold 0.5 almost no positives; recall drops.
- *Root cause:* rare positives plus weak features: predicting "no failure" is right 97 % of the time, so an unweighted model
  learns to stay quiet. Accuracy would look excellent and is useless here.
- *Fix:* include the error-trend features, weight the rare class, judge by recall/precision instead of accuracy.

**Fault C — Traffic does not move after the cost change**

- *Break it:* apply `ip ospf cost 1000` only on R1 Gi0/1.
- *Symptoms:* R1 → R2 uses LINK-08, but `R2# show ip route 10.0.10.0` still points to 10.255.12.1 — the return path stays on
  the link predicted to fail (asymmetric routing).
- *Diagnose:* `show ip ospf interface brief` on both routers; `traceroute` from R2 sourced from its Loopback10.
- *Fix:* set the cost on both ends. Proactive actions need the same verification as any change.

**Fault D — The capacity forecast is far off for one link**

- *Break it:* in `fleet_ml.generate()` add `+ (25 if day > 24 and link == "LINK-02" else 0)` to `util`, regenerate, `forecast`.
- *Symptoms:* LINK-02's test MAE jumps; the line fitted on days 1–23 cannot know about the step on day 25.
- *Root cause:* a trend model extrapolates the past; a new customer is a **change point**, not a trend.
- *Fix:* feed known business events into planning; retrain after a change point; watch MAE as a health signal for the model.

## 12. Final Solution

- `data/model.json` trained on days 1–20; at the chosen threshold the model finds all six test failure-days with far fewer
  false alarms than the CRC rule; the LINK-07 alert appears on day 23.
- Capacity forecast lists LINK-06, LINK-04 and LINK-01 as the next links to reach 80 %, with test MAE ≈ 2–3 percentage points.
- R1/R2: LINK-07 costed out (`ip ospf cost 1000` on both Gi0/1) before the predicted failure, then restored —
  [R1](configs/final/R1.cfg) and [R2](configs/final/R2.cfg) show the state before and after the action.

## 13. Lessons Learned

- Predictive models learn from labelled history; the quality of features and labels matters more than the algorithm.
- Split time series by time, fit preprocessing on training data only, and measure precision and recall — accuracy hides
  failure on rare events.
- The threshold is a business decision that trades missed incidents against false alarms; document it.
- Weights show what a model relies on, not what causes failures; correlated features share or swap weight.
- A prediction is only valuable when it triggers an action that is itself verified — here an OSPF cost change checked with
  `show ip route` and `traceroute` on both directions.

### References

- scikit-learn — Logistic regression: <https://scikit-learn.org/stable/modules/linear_model.html#logistic-regression>
- Google Machine Learning Crash Course — classification metrics: <https://developers.google.com/machine-learning/crash-course/classification>
- RFC 2328 — OSPF Version 2 (interface cost): <https://www.rfc-editor.org/rfc/rfc2328>
- Cisco IOS IP Routing: OSPF Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_ospf/configuration/15-mt/iro-15-mt-book.html>

## 14. Cleanup and Reset

1. **Generated files:** `rm -f data/fleet.csv data/model.json`; undo any edits to `scripts/` (`git checkout -- scripts`).
2. **Python:** `deactivate; rm -rf .venv`.
3. **Routers:** `no ip ospf cost 1000` and `no shutdown` on Gi0/1 of R1 and R2 if still present; or delete the CML lab / GNS3
   project, or reload with `configs/final`.
