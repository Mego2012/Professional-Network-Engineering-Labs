# Certification Gap Analysis

Snapshot of 2026-12-09, after mapping the existing curriculum to the official blueprints.
The live numbers are always in [COVERAGE.md](../../COVERAGE.md) (`python3 tools/coverage.py`).

A **topic** is a leaf of the official blueprint. It is **complete** when a module teaches it and at
least **3 labs** practise it at the levels fundamentals, intermediate and advanced.
A **lab slot** is one missing lab for one topic. One lab usually covers several related topics, so
the number of new labs needed is lower than the number of slots.

| Certification | Status | Topics | With theory | With ≥1 lab | Complete | Missing theory | Missing lab slots | Completion | Gap analysis |
|---|---|---|---|---|---|---|---|---|---|
| CCNA 200-301 v1.1 | current (until 2027-02-02) | 97 | 95 | 70 | 37 | 2 | 125 | 38.1% | [ccna-200-301-v1.1](ccna-200-301-v1.1.md) |
| CCNA 200-301 v2.0 | upcoming (2027-02-03) | 52 | 44 | 41 | 24 | 8 | 54 | 46.2% | [ccna-200-301-v2.0](ccna-200-301-v2.0.md) |
| CCNP ENCOR 350-401 v1.2 | current | 47 | 43 | 35 | 0 | 4 | 94 | 0% | [encor-350-401-v1.2](encor-350-401-v1.2.md) |
| CCNP ENARSI 300-410 v1.1 | current | 45 | 41 | 36 | 0 | 4 | 64 | 0% | [enarsi-300-410-v1.1](enarsi-300-410-v1.1.md) |
| Microsoft AZ-802 | current | 115 | 62 | 52 | 0 | 53 | 283 | 0% | [az-802](az-802.md) |
| Veeam VMCE+ (VBR v13 course objectives) | current | 16 | 12 | 11 | 0 | 4 | 32 | 0% | [veeam-vmce-plus](veeam-vmce-plus.md) |
| Kaspersky KSC (no public exam) | no-public-exam | 12 | 12 | 12 | 0 | 0 | 21 | 0% | [kaspersky-ksc](kaspersky-ksc.md) |
| Fortinet NSE 4 FortiOS 7.6 | current | 11 | 0 | 0 | 0 | 11 | 33 | 0% | [fortinet-nse4-fortios-7.6](fortinet-nse4-fortios-7.6.md) |
| Sophos Firewall support exam | current | 21 | 0 | 0 | 0 | 21 | 63 | 0% | [sophos-firewall-network-support](sophos-firewall-network-support.md) |
| **Total (active)** | | **416** | **309** | **257** | **61** | **107** | **769** | **14.7%** | |

Retired, kept for reference and not a coverage target: AZ-800 and AZ-801 (retired 2026-09-30).

## Why most certifications show 0%

Most of the existing labs were written before the 3-lab rule and have no `level`. A topic is complete
only when its labs cover all three levels, so these certifications stay at 0% until their modules are
upgraded. CCNA, already upgraded, shows the effect: 37 topics became complete as soon as each module
had three levelled labs.

## Source limitations

| Certification | Limitation |
|---|---|
| Veeam VMCE+ | Veeam publishes no exam objective list. The registry uses the official objectives of the mandatory VBR v13 course; the Veeam ONE and Recovery Orchestrator course objectives are not public |
| Fortinet NSE 4 | The detailed exam description needs a Fortinet login. The registry uses the official public topics of the FortiOS 7.6 Administrator course |
| Sophos | Uses the official public Sophos Firewall support exam topics. The Engineer/Architect outlines need a partner login |
| Kaspersky | No public certification exam. The registry is the repository's own curriculum, based on the official KSC 15.1 documentation |
| AZ-802 | 23 topics need an Azure subscription (Arc, Azure Files, Azure Monitor, Azure VMs, Update Manager). Those labs state the cost and the free-trial options |

## Implementation order

1. **CCNA v1.1 to 100%:** add modules 18 (FHRP) and 19 (QoS) and labs for the topics with fewer than 3 labs.
2. **Windows Server / AZ-802:** finish the interrupted 3-lab wave, then add the missing on-premises topics, then the Azure topics.
3. **ENCOR, then ENARSI:** level the existing labs, add the missing topics (design, Catalyst Center, BFD, BGP IPv6, …), then fill the lab slots.
4. **Veeam and Kaspersky:** level the existing labs, then add the missing topics (Software Appliance, NAS backup, Enterprise Manager, plug-ins).
5. **Fortinet and Sophos:** build the new `firewalls/` track from the module proposals in their gap analyses.
6. **CCNA v2.0:** close the 8 v2.0-only topics before the exam goes live on 2027-02-03.
