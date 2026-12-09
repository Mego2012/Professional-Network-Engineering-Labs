# Lab Audit and the 3-Lab Rule

This document records the repository audit that introduced the permanent
[3-lab rule](conventions/STYLE-GUIDE.md#lab-rule) and tracks the upgrade.
Live per-topic numbers are always in [LAB-INDEX.md](../LAB-INDEX.md#topic-coverage-3-lab-rule).

## Baseline audit (2026-12-09, before the upgrade)

| Track | Topics (modules) | Labs | Labs per topic | Labs missing to reach 3 per topic |
|---|---|---|---|---|
| CCNA | 17 | 20 | 14 × 1, 3 × 2 | 31 |
| CCNP ENCOR | 20 | 20 | 20 × 1 | 40 |
| CCNP ENARSI | 10 | 10 | 10 × 1 | 20 |
| Windows Server | 22 | 22 | 22 × 1 | 44 |
| Veeam Backup & Replication | 6 | 6 | 6 × 1 | 12 |
| Kaspersky Security Center | 6 | 6 | 6 × 1 | 12 |
| **Total (modules)** | **81** | **84** | no topic had 3 labs | **159** |

Not counted as topics: the 10 enterprise projects (capstones that combine many topics) and the 39
troubleshooting tickets (single-fault exercises). Both remain as they are.

Gaps outside the modules:

| Area | State before | Decision |
|---|---|---|
| Automation | 11 standalone projects, no topic structure | Regroup into topics with 3 progressive labs each, reusing the existing project code |
| GNS3 and CML | Guides and tools (`gns3_lab.py`, `gns3_launcher.py`, `cml_lab.py`), no practical labs | New *Lab Platforms* track with 3 labs per platform |
| Firewalls (FortiGate, Sophos) | Not present (only Cisco IOS Zone-Based Firewall inside other modules) | New *Firewalls* track |

## Rule and enforcement

- `tools/validate_structure.py` fails CI for any topic with fewer than 3 labs, or with labs that do not
  cover the levels `fundamentals`, `intermediate` and `advanced`. It also fails labs without section
  *14. Cleanup and Reset* or without `level` / `requirements` in lab.yaml.
- `tools/lab-rule-pending.txt` lists the modules written before the rule. They produce warnings only,
  until each one is upgraded. The file is deleted when the upgrade is complete, so the rule becomes
  unconditional.
- `LAB-INDEX.md` shows per-topic coverage and, for every lab, whether it runs on CML-Free.

## Upgrade plan (waves)

| Wave | Scope | New labs (approx.) |
|---|---|---|
| 1 | CCNA, 17 topics | 31 |
| 2 | Windows Server, 22 topics | 44 |
| 3 | CCNP ENCOR, 20 topics | 40 |
| 4 | CCNP ENARSI, 10 topics | 20 |
| 5 | Veeam and Kaspersky, 12 topics | 24 |
| 6 | Firewalls (new), Lab Platforms (new), Automation topics | ~42 |

Each wave is validated and merged before the next one starts. Every lab is `static-review` unless it was actually run.
