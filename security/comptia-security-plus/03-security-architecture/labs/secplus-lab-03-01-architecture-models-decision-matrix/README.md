# Lab 03-01 — Architecture Models: Decision Matrix for Cloud, Serverless, Hybrid, On-Premises, OT and Air-Gapped Designs

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-03-01-architecture-models-decision-matrix` |
| Track / Module | Security — CompTIA Security+ — [03 Security Architecture](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 90 minutes |
| Platforms | Any OS with Python 3; one Ubuntu Server 24.04 VM (VirtualBox, Hyper-V, VMware Workstation) for the segmentation demo |
| Requirements | Python 3.10+ with PyYAML; Ubuntu Server 24.04 LTS VM with iproute2 (all free) |
| Exam mapping | CompTIA Security+ SY0-801 — 3.1 (3.1.a, 3.1.b, 3.1.c) |
| Validation status | `arch_matrix.py` was executed (Python 3.13) while writing the lab; its output is real. `segmentation_demo.sh` passed ShellCheck; the writing environment did not support VLAN-filtering bridges, so its output is representative |

## 1. Objective

- Compare **architecture and infrastructure concepts**: cloud (public, private, community, **hybrid**,
  **multicloud**, **serverless**, **IaC**), **on-premises**, **OT**, **air-gapped networks**, **microservices**,
  and **logical vs physical segmentation** (3.1.a).
- Weigh **technical considerations** — availability, resilience, proprietary vs open source, usability,
  responsibility (shared responsibility), compute, power requirements, ease of recovery (3.1.b).
- Weigh **business considerations** — data sovereignty, data classification, cost, ownership, environmental
  requirements, scalability, risk (3.1.c).
- Use a weighted decision matrix, then challenge its result with security judgement.
- See the practical difference between logical segmentation, physical segmentation and an air gap.

## 2. Scenario

A regional healthcare and manufacturing group (synthetic) must place four workloads: a public website, patient
records (in-country data residency required), a plant SCADA system (no Internet), and an image-thumbnail service
with spiky demand. The CIO wants "everything in the cloud"; the plant manager wants "nothing in the cloud". You
produce a defensible recommendation per workload.

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| ARCH01 | Any OS with Python 3 + PyYAML | Decision matrix | Yes |
| SEG01 | Ubuntu Server 24.04 VM | Network namespace segmentation demo | Yes |

## 4. Topology

```mermaid
flowchart LR
    subgraph Logical["Logical segmentation (one bridge, VLANs)"]
      IT1["it1 10.10.10.1<br/>VLAN 10"] --- BR["br-shared"] --- OT1["ot1 10.10.10.2<br/>VLAN 20"]
    end
    subgraph Physical["Physical segmentation (two bridges)"]
      IT2["it2 10.20.20.1"] --- BRI["br-it"]
      OT2["ot2 10.20.20.2"] --- BRO["br-ot"]
    end
    HMI["hmi (air gap: loopback only)"]
```

## 5. IP Addressing Table

| Namespace | Interface | IPv4 | Segment |
|---|---|---|---|
| it1 | eth0 | 10.10.10.1/24 | VLAN 10 on br-shared |
| ot1 | eth0 | 10.10.10.2/24 | VLAN 20 on br-shared |
| it2 | eth0 | 10.20.20.1/24 | br-it |
| ot2 | eth0 | 10.20.20.2/24 | br-ot |
| hmi | lo | 127.0.0.1 | none |

Same subnet on purpose: only the segmentation decides reachability.

## 6. VLAN Table

| VLAN | Name | Members |
|---|---|---|
| 10 | IT | v-it1 (untagged, PVID) |
| 20 | OT | v-ot1 (untagged, PVID) |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/models.yaml](data/models.yaml) | Scores (1–5) of eight models on twelve considerations, plus hard constraints |
| [data/workloads.yaml](data/workloads.yaml) | Four workloads with classification, hard requirements and weights |
| [scripts/arch_matrix.py](scripts/arch_matrix.py) | Weighted decision matrix with exclusions |
| [scripts/segmentation_demo.sh](scripts/segmentation_demo.sh) | `up`, `test`, `down` for the namespace demo |

## 8. Implementation Steps

**Task 1 — Understand the models.** Fill a table for each model: who owns the hardware, who patches the OS, who
configures identity and data protection (shared responsibility), how it scales, how it recovers, typical
lock-in (proprietary vs open source). Use the module README section 3.1.

**Task 2 — Run the matrix.**

```bash
pip install pyyaml
python3 scripts/arch_matrix.py data/models.yaml data/workloads.yaml
```

**Task 3 — Challenge the result.** The matrix ranks *private cloud* first for plant SCADA. What does it not
know? (Safety and real-time latency of OT, vendor support for virtualised controllers, OT protocols without
authentication, the value of physical separation.) Add a `safety` consideration to `models.yaml` (air-gapped 5,
on-premises 4, private-cloud 2, others 1), weight it 5 for plant-scada, and re-run. Record how much the answer
depends on the weights you chose — that is the *risk* in the decision.

**Task 4 — Business considerations.** For patient records: which models are excluded by data sovereignty, and
why does classification *confidential* raise the weight of ownership? For the thumbnailer: why do serverless cost
and scalability win, and which responsibilities move to the provider? Note the IaC requirement: whatever you
choose, define it as code (lab 03-06).

**Task 5 — Segmentation demo on SEG01.**

```bash
sudo bash scripts/segmentation_demo.sh up
sudo bash scripts/segmentation_demo.sh test
sudo bash scripts/segmentation_demo.sh down
```

The test changes one port's VLAN and repeats the ping: logical segmentation is one configuration change away from
being bridged; physical segmentation needs a cable; an air gap needs a person carrying media (which is why
removable media control matters in air-gapped sites).

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Responsibility table for eight models | Notes |
| 2 | Matrix output reproduced; excluded models explained | Section 10 |
| 3 | After adding `safety`, plant-scada ranks air-gapped or on-premises first; you explain the sensitivity to weights | Re-run |
| 4 | Segmentation test: logical blocked, physical blocked, then logical reachable after one VLAN change | `segmentation_demo.sh test` |
| 5 | One-paragraph recommendation per workload with technical and business reasons | Notes |

## 10. Expected Output

Real output (Python 3.13):

```text
$ python3 scripts/arch_matrix.py data/models.yaml data/workloads.yaml
public-website [public]
    95.2  serverless
    83.8  public-cloud-iaas
    75.2  multicloud
   excluded: air-gapped (needs internet=False)
patient-records [confidential]
    80.9  private-cloud
    78.2  hybrid
    70.9  on-premises
   excluded: public-cloud-iaas (data residency not assured); serverless (needs long_running_state=False); multicloud (data residency not assured); air-gapped (needs internet=False)
plant-scada [critical]
    86.0  private-cloud
    76.0  on-premises
    65.0  air-gapped
   excluded: public-cloud-iaas (requires internet-connected provider); serverless (needs long_running_state=False); hybrid (requires internet-connected provider); multicloud (requires internet-connected provider); community-cloud (requires internet-connected provider)
image-thumbnailer [internal]
   100.0  serverless
    88.4  public-cloud-iaas
    77.9  multicloud
   excluded: air-gapped (needs internet=False)
```

Representative `segmentation_demo.sh test` output:

```text
logical  (same bridge, VLAN 10->20) blocked
physical (separate bridges)        blocked
air gap  (hmi interfaces): lo
logical after ONE port VLAN change reachable
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Fix |
|---|---|---|---|---|
| T1 | Run `up` twice | `File exists` errors | `ip netns list` | Run `down` first; scripts should be idempotent |
| T2 | Create `br-shared` without `vlan_filtering 1` | it1 reaches ot1 although VLANs are set | `ip -d link show br-shared` | Enable VLAN filtering; without it the bridge ignores VIDs |
| T3 | Give all weights the value 5 | Ranking flattens; decisions become arbitrary | Matrix output | Weights must reflect the workload's real priorities agreed with the owner |
| T4 | Remove `data_residency` from patient-records | Public cloud wins | Compare runs | Hard legal requirements are filters, not weights |

## 12. Final Solution

| Workload | Recommendation | Key reasons |
|---|---|---|
| Public website | Serverless/static hosting or public cloud IaaS behind a CDN | Availability, scalability, cost; public data |
| Patient records | Private cloud or hybrid with in-country hosting, IaC-defined | Sovereignty, ownership, classification |
| Plant SCADA | On-premises OT network, physically segmented; air-gapped for safety-critical cells | Safety, availability, legacy protocols |
| Thumbnailer | Serverless | Spiky demand, low data sensitivity, provider handles OS and scaling |

## 13. Lessons Learned

- Every model shifts responsibilities; none removes them.
- Legal and safety requirements are filters; cost and convenience are weights.
- Logical segmentation is cheap and flexible but one misconfiguration from failure; physical segmentation and air
  gaps cost usability and recovery speed.
- Decision matrices make assumptions visible — they do not replace judgement.

## 14. Cleanup and Reset

```bash
sudo bash scripts/segmentation_demo.sh down
```

Restore `data/models.yaml` if you edited it (`git checkout -- data/models.yaml`).
