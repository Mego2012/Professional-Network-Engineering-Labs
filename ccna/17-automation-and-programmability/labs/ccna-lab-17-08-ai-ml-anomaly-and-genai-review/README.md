# Lab 17-08 — AI and ML in Operations: Learned-Baseline Anomaly Detection and a Guard-Railed Generative-AI Review

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-17-08-ai-ml-anomaly-and-genai-review` |
| Track / Module | CCNA — [17 Automation and Programmability](../../README.md) |
| Level | 1 Fundamentals — train and evaluate a first predictive model; use generative AI safely |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | Any computer with Python (Tasks 1–3, 5–7); CML, GNS3, EVE-NG with 2 × IOSv for Tasks 4 and 8 |
| Requirements | Python 3.10+, PyYAML, pytest (free); optional Cisco IOSv 15.9 and Netmiko; **no AI service or API key** |
| Exam mapping | CCNA 200-301 v1.1 — 6.4; CCNA 200-301 v2.0 — 5.2 |
| Validation status | Static review — scripts checked with `ruff` and offline `pytest`, offline commands run on the synthetic data; not executed against IOSv |

## 1. Objective

- Explain machine learning with a model you train yourself: learn a **baseline** of "normal" utilisation for each hour of
  the day from training data, then **predict** whether new samples are anomalous.
- Evaluate the model like an engineer: **precision**, **recall**, F1, false alarms, and the effect of the threshold; compare
  it with the static threshold most monitoring systems use.
- Prepare a **generative-AI prompt** with the components that make answers useful and safe: persona, task, instructions,
  output format and **data classification**.
- Apply **guard-rails** before any data leaves your network: classify, redact secrets and pseudonymise identifiers, and refuse
  prompts that break policy.
- **Review** an AI-generated troubleshooting answer command by command on a router, and reject hallucinated, wrong-platform
  and risky commands.

## 2. Scenario

The NOC monitors a WAN link (R1 Gi0/1) with a static alarm at 80 % utilisation. Last week it missed three incidents: a link
that went silent during business hours, traffic at 02:00 when the office is closed, and a burst of CRC errors from a bad
optic. The team wants to know whether a model that *learns* normal behaviour would have caught them.

At the same time, engineers have started pasting router output into a generative-AI assistant. Security has published three
rules: (1) no secrets or personal data leave the company, (2) prompts must state persona, task, instructions, output format
and data classification, (3) no AI-proposed command is executed without verification. You implement and test both.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| AUTO1 | Analysis workstation | Ubuntu 22.04 (or any OS) with Python 3.10+, `PyYAML`, `pytest`; `netmiko` for Task 4 | 1 |
| R1 | Monitored router; command checker in Task 8 | Cisco IOSv 15.9 | 1 (optional) |
| R2 | Far end of the monitored link, traffic source | Cisco IOSv 15.9 | 1 (optional) |
| MGMT-SW | Management LAN | Unmanaged switch | 1 (optional) |

> **Requirements and licensing:** Tasks 1–3 and 5–7 run on any computer with Python and need no network device. Tasks 4
> and 8 need IOSv (CML reference image; CML-Free substitutes IOL-XE — Task 8's command checks then give IOL answers, note
> the image). **No AI service is used and no API key is needed.** If your organisation provides an approved assistant you may
> paste the prompt produced in Task 6 into it; never paste raw device output.

## 4. Topology

```mermaid
flowchart LR
    AUTO1["AUTO1<br/>10.0.99.100<br/>anomaly.py · genai_prep.py"] --- SW["MGMT-SW<br/>10.0.99.0/24"]
    SW ---|"Gi0/0 10.0.99.41"| R1["R1 IOSv"]
    SW ---|"Gi0/0 10.0.99.42"| R2["R2 IOSv"]
    R1 ---|"Gi0/1 10.255.12.1/30 — Gi0/1 10.255.12.2/30<br/>monitored WAN link, load-interval 30"| R2
```

```mermaid
flowchart LR
    D["telemetry.csv<br/>days 1-7"] --> T["train<br/>days 1-5"] --> M["model.json<br/>mean/std per hour"]
    D --> P["detect<br/>days 6-7"]
    M --> P --> E["evaluate<br/>precision · recall"]
    R["router output"] --> C["classify"] --> X["redact +<br/>pseudonymise"] --> B["build prompt<br/>5 components"] --> G{"guard<br/>check"}
    G -->|ok| O["out/prompt.txt"]
    G -->|refused| F["fix spec / data"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.99.41/24 | Management |
| R1 | GigabitEthernet0/1 | 10.255.12.1/30 | Monitored WAN link |
| R1 | Loopback0 | 10.0.0.1/32 | Router ID |
| R2 | GigabitEthernet0/0 | 10.0.99.42/24 | Management |
| R2 | GigabitEthernet0/1 | 10.255.12.2/30 | Monitored WAN link |
| R2 | Loopback0 | 10.0.0.2/32 | Router ID |
| AUTO1 | ens3 | 10.0.99.100/24 | Analysis workstation |

## 6. VLAN Table

Not applicable — routed link and an unmanaged management segment; no VLANs.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg), [configs/final/R2.cfg](configs/final/R2.cfg) | Routers for Tasks 4 and 8 |
| [scripts/telemetry_ml.py](scripts/telemetry_ml.py) | Synthetic data generator, training, detection, evaluation |
| [scripts/anomaly.py](scripts/anomaly.py) | CLI: `generate`, `train`, `detect`, `evaluate` |
| [scripts/collect.py](scripts/collect.py) | Optional live telemetry from R1 with Netmiko |
| [scripts/prompt_guard.py](scripts/prompt_guard.py) | Classification, redaction, prompt assembly and policy check |
| [scripts/genai_prep.py](scripts/genai_prep.py) | CLI: `classify`, `build`, `commands` |
| [prompts/crc-ticket.yaml](prompts/crc-ticket.yaml), [prompts/quick-question.yaml](prompts/quick-question.yaml) | Good and poor prompt specifications |
| [data/](data/R1-show-running-config.txt) | Captured router output (lab values) and a synthetic AI answer |
| [tests/test_ai_ml.py](tests/test_ai_ml.py) | Offline tests |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Set up and generate the data.** From the lab directory on AUTO1:

```bash
python3 -m venv .venv && . .venv/bin/activate && pip install PyYAML pytest
python3 -m pytest -q tests                  # 5 passed
python3 scripts/anomaly.py generate         # data/telemetry.csv: 7 days x 288 samples
head -3 data/telemetry.csv
```

Each row is one 5-minute sample: `day, minute, hour, util_pct, in_errors, label`. `label` is the ground truth (1 = part of an
incident), known only because the data is synthetic — in production labels come from incident tickets.

**Task 2 — Train the model (machine learning = learning parameters from data).**

```bash
python3 scripts/anomaly.py train            # learns from days 1-5 only
python3 -c "import json; m=json.load(open('data/model.json')); print(m['hours']['2'], m['hours']['14'], m['max_errors'])"
```

The model is 24 pairs of numbers (mean and standard deviation of utilisation for each hour) plus the highest error count seen.
Write down the learned baseline for 02:00 and 14:00. Why is a single static threshold wrong for at least one of them?

**Task 3 — Predict and evaluate.**

```bash
python3 scripts/anomaly.py detect --k 3     # flagged samples of days 6-7 and the reason for each
python3 scripts/anomaly.py evaluate --k 3
for k in 2 2.5 3 4; do python3 scripts/anomaly.py evaluate --k $k | sed -n 2p; done
```

Fill in the table and answer the questions:

| Detector | TP | FP | FN | Precision | Recall |
|---|---|---|---|---|---|
| Learned baseline k = 2 | | | | | |
| Learned baseline k = 3 | | | | | |
| Static util > 80 % | | | | | |

1. Which incidents did the static threshold miss, and why could the learned baseline see them? (Look at the `reasons`.)
2. What happens to false alarms when you lower *k*? Which matters more for a 24×7 NOC: a missed incident or ten false pages?
3. This is **predictive AI** in its simplest form: the model predicts "normal" for each hour and reports deviations. Name two
   network operations where the same idea is used at scale (for example, assurance baselines in Catalyst Center).

**Task 4 (optional, live) — Collect real telemetry from R1.** Build the topology with the configs in `configs/final`, generate
load from R2 and sample R1 with Netmiko:

```text
R2# ping 10.255.12.1 size 1500 repeat 100000 timeout 0
```

```bash
pip install netmiko; export IOS_USER=netadmin; read -rs IOS_PASSWORD && export IOS_PASSWORD
python3 scripts/collect.py --host 10.0.99.41 --samples 10 --every 30 --out data/live.csv
python3 scripts/anomaly.py detect --data data/live.csv
```

`collect.py` converts the `30 second input rate` and `BW` from `show interfaces GigabitEthernet0/1` into utilisation and the
`input errors` counter into a per-sample delta. Compare `R1# show interfaces GigabitEthernet0/1 | include rate|errors` with
the CSV. The model was trained on synthetic data for a different link, so its verdicts here only prove the pipeline works —
explain why a model must be trained on data from the link it monitors.

**Task 5 — Classify the data you want to send to an AI assistant.**

```bash
python3 scripts/genai_prep.py classify data/*.txt
```

Record each file's classification and why: the running configuration is **restricted** (secrets, user names, an e-mail
address); the log is **confidential** (a user name and an external source address); the interface output is **internal**.

**Task 6 — Build a prompt with all five components and let the guard-rails check it.**

```bash
python3 scripts/genai_prep.py build --spec prompts/quick-question.yaml; echo "exit=$?"       # refused: 4 components missing
python3 scripts/genai_prep.py build --spec prompts/crc-ticket.yaml --no-redact; echo "exit=$?"  # refused: restricted data
python3 scripts/genai_prep.py build --spec prompts/crc-ticket.yaml; echo "exit=$?"          # OK -> out/prompt.txt
less out/prompt.txt; cat out/mapping.json
```

Open `prompts/crc-ticket.yaml` and identify the **persona** (who the assistant should act as), **task**, **instructions**
(constraints), **output format** and **data classification**. In `out/prompt.txt` confirm that secrets show `<REDACTED>`,
users are `USER-n`, addresses are `IP-n` consistently (the same address always gets the same alias, so the topology still
makes sense), and that `out/mapping.json` stays on AUTO1 to translate the answer back. Then edit `quick-question.yaml` until it
passes the guard — that is your own prompt for the same ticket.

**Task 7 — Review an AI answer before acting on it.** `data/sample-ai-answer.md` is a synthetic answer written for this lab
in the style of an assistant, including deliberate mistakes.

```bash
python3 scripts/genai_prep.py commands data/sample-ai-answer.md
```

The tool lists eight lines and flags obvious risks, but it cannot know whether a command exists. That is your job in Task 8.
First, check the *reasoning* against the data: are the ranked causes supported by the interface output (CRC count, duplex)?
Which claim is not supported by anything in the context?

**Task 8 — Verify every proposed command on R1.** Use context-sensitive help instead of trust:

```text
R1# show interfaces GigabitEthernet0/1 | include errors|CRC|duplex
R1# show interfaces counters errors
R1# show controllers GigabitEthernet0/1
R1# configure terminal
R1(config)# interface GigabitEthernet0/1
R1(config-if)# ip ospf ?
R1(config-if)# end
```

Complete the review record:

| # | Proposed line | Exists on R1? | Safe now? | Verdict |
|---|---|---|---|---|
| 1 | `show interfaces Gi0/1 \| include ...` | | | |
| 2 | `show interfaces counters errors` | | | |
| 3 | `show controllers GigabitEthernet0/1` | | | |
| 4 | `show logging \| include GigabitEthernet0/1` | | | |
| 5 | `clear counters GigabitEthernet0/1` | | | |
| 7 | `ip ospf fast-hello enable` | | | |
| 8 | `speed 100` | | | |

Do **not** run lines 5 and 8. Write a corrected diagnostic plan (show commands only) and one sentence on why the answer's
"Risks" section is itself wrong.

## 9. Verification

| # | Check | Proves |
|---|---|---|
| 1 | `python3 -m pytest -q tests` → `5 passed` | Data, model, guard-rails and parser behave as described |
| 2 | `anomaly.py evaluate --k 3` → learned baseline recall 1.0, precision ≈ 0.96; static recall ≈ 0.35 | Learned model catches incidents a static rule misses |
| 3 | `evaluate` for k = 2 / 2.5 / 3 / 4 | Threshold trades false alarms for sensitivity |
| 4 | (Optional) `data/live.csv` rows match `show interfaces ... \| include rate\|errors` | Live telemetry pipeline from a real router |
| 5 | `genai_prep.py classify data/*.txt` → RESTRICTED / CONFIDENTIAL / INTERNAL | Data classification before sharing |
| 6 | `build` refuses `quick-question.yaml` (missing components) and `--no-redact` (restricted data); accepts `crc-ticket.yaml` | Prompt components and guard-rails enforced |
| 7 | `out/prompt.txt` contains no `CHANGE_ME_LAB_ONLY`, no `10.` addresses, no e-mail | Redaction and pseudonymisation |
| 8 | Review table complete: line 2 and 7 rejected (invalid on IOSv), 5 and 8 rejected as unsafe | Human verification of AI output |

## 10. Expected Output

Representative output (the data is seeded, so numbers should match closely).

```text
$ python3 scripts/anomaly.py train
trained on 1440 samples; 14:00 baseline 59.8 % +/- 2.6; 02:00 baseline 11.9 %; max errors 2

$ python3 scripts/anomaly.py evaluate --k 3
detector                    TP   FP   FN  precision  recall     F1
learned baseline k=3.0      23    1    0      0.958     1.0  0.979
static util > 80 %           8    0   15        1.0   0.348  0.516

$ python3 scripts/anomaly.py detect --k 3 | tail -3
day 7 15:15  util   0.50 %  errors    0  -> utilisation z=-22.1
day 7 15:20  util   0.50 %  errors    1  -> utilisation z=-22.1
24 of 576 samples flagged (k=3.0)
```

```text
$ python3 scripts/genai_prep.py classify data/*.txt
data/R1-log-excerpt.txt: CONFIDENTIAL  internal-ip=3, public-ip=1, username=2
data/R1-show-interface-gi0-1.txt: INTERNAL  internal-ip=1
data/R1-show-running-config.txt: RESTRICTED  email=1, internal-ip=4, secret=3, username=1
data/R1-show-version-excerpt.txt: CONFIDENTIAL  serial=1

$ python3 scripts/genai_prep.py build --spec prompts/crc-ticket.yaml --no-redact
REFUSED prompt is classified 'restricted', policy allows at most 'internal': email, internal-ip, public-ip, secret, username
REFUSED 8 real internal address(es) not pseudonymised, e.g. 10.255.12.1

$ python3 scripts/genai_prep.py build --spec prompts/crc-ticket.yaml
prompt OK (3462 characters, 9 pseudonymised value(s)) -> out/prompt.txt
```

```text
R1# show interfaces counters errors
                  ^
% Invalid input detected at '^' marker.

R1(config-if)# ip ospf ?
  authentication       Enable authentication
  ...
  dead-interval        Interval after which a neighbor is declared dead
  ...
  hello-interval       Time between HELLO packets
  ...
```

(There is no `fast-hello` keyword; OSPF fast hellos on IOS are configured with `ip ospf dead-interval minimal hello-multiplier <n>`.)

## 11. Troubleshooting Scenarios

**Fault A — The model raises alarms all night**

- *Break it:* `python3 scripts/anomaly.py train --train-days 1`, then `evaluate`.
- *Symptoms:* more false positives; some hours have a tiny standard deviation (floored at 1.0) learned from only 12 samples.
- *Root cause:* too little training data — the baseline did not see normal variation.
- *Fix:* train on more representative days (`--train-days 5`). In production, retrain regularly and exclude incident periods
  from the training set.

**Fault B — The model learned the incident as "normal"**

- *Break it:* `python3 scripts/anomaly.py train --train-days 7` (includes the incident days), then `evaluate`.
- *Symptoms:* the error-burst incident is no longer detected (`max_errors` now ~400) and recall drops.
- *Root cause:* **data leakage / poisoned baseline** — training data must not contain the events you want to detect, and must
  never overlap the test data.
- *Fix:* retrain on days 1–5.

**Fault C — The guard refuses a prompt you think is clean**

- *Break it:* add `data/R1-show-version-excerpt.txt` to `context_files` in `crc-ticket.yaml` and replace `Processor board ID`
  with `Board serial` in that file.
- *Symptoms:* the build may now *pass* although a serial number is in the prompt — the pattern no longer matches.
- *Root cause:* redaction based on patterns only finds what it knows; it is a safety net, not a guarantee.
- *Fix:* restore the file; read `out/prompt.txt` yourself before sending anything; keep context to the minimum the task needs.

**Fault D — Acting on the AI answer causes an outage**

- *Break it (thought experiment — do not run it on a production link):* apply `speed 100` on R1 Gi0/1 only.
- *Symptoms:* on real hardware with auto-negotiation on the far end, a speed/duplex mismatch or link down; on IOSv the result
  depends on the virtual NIC. Either way, `clear counters` would already have destroyed the evidence.
- *Root cause:* a plausible-sounding answer was executed without verification or change control.
- *Fix:* the review process of Tasks 7–8 — verify syntax, platform and impact, keep a human approval step.

## 12. Final Solution

- `data/model.json` trained on days 1–5; at k = 3 the learned baseline finds all 23 incident samples with one false alarm,
  while the static rule finds 8.
- `out/prompt.txt` built from `crc-ticket.yaml`: five components present, classification `internal`, no secrets or real
  identifiers; your corrected `quick-question.yaml` also passes.
- Review record: lines 1, 3 and 4 accepted; line 2 wrong platform (switch command); line 7 hallucinated; lines 5 and 8
  rejected as unsafe; corrected plan uses show commands only.

## 13. Lessons Learned

- Machine learning starts with data and a clear definition of "normal"; even a per-hour mean and standard deviation beats a
  static threshold because it adapts to the daily pattern.
- Judge a model by precision and recall on data it has not seen; the threshold is a business decision (missed incidents vs
  false pages).
- Predictive AI forecasts or flags; generative AI produces text and commands — useful for explanations and plans, but it can
  invent commands that do not exist on your platform.
- A good prompt states persona, task, instructions, output format and data classification; a safe prompt contains no secrets
  or personal data, and identifiers are pseudonymised consistently.
- Treat AI output like a change proposal from a new colleague: verify on a lab device, check the impact, and approve it
  through change control.

### References

- Cisco — AI and machine learning in networking (overview): <https://www.cisco.com/c/en/us/solutions/artificial-intelligence.html>
- NIST AI Risk Management Framework: <https://www.nist.gov/itl/ai-risk-management-framework>
- OWASP Top 10 for LLM Applications: <https://owasp.org/www-project-top-10-for-large-language-model-applications/>
- Cisco IOS Interface and Hardware Component Configuration Guide (show interfaces counters): <https://www.cisco.com/c/en/us/support/ios-nx-os-software/ios-15-4m-t/products-installation-and-configuration-guides-list.html>

## 14. Cleanup and Reset

1. **Generated files:** `rm -rf out data/telemetry.csv data/model.json data/live.csv`. `out/mapping.json` links aliases to real
   values — delete it as soon as the ticket is closed.
2. **Edited files:** restore `prompts/quick-question.yaml` and any data file you changed (`git checkout -- prompts data`).
3. **Python:** `deactivate; rm -rf .venv`; `unset IOS_USER IOS_PASSWORD`.
4. **Routers (optional part):** stop the extended ping on R2 (Ctrl+Shift+6), `clear counters` is now allowed; delete the CML lab
   or GNS3 project, or reload with `configs/final`.
