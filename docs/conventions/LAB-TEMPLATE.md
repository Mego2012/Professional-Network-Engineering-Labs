# Lab README Template

Copy this skeleton into `<lab-id>/README.md`. All 13 numbered level-2 headings
are mandatory and must appear **in this order with these exact titles**
(validator: `tools/validate_structure.py`). If a section does not apply, keep the
heading and write a one-line justification (for example, "Not applicable — this
lab has no Layer 2 segmentation").

````markdown
# <Lab title>

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-06-01-vlans-trunking` |
| Track / Module | CCNA — 06 VLANs and Trunking |
| Difficulty | Beginner / Intermediate / Advanced / Expert |
| Estimated time | 60 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Exam mapping | CCNA 200-301 v1.1 — 2.1, 2.2 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective
What the learner will be able to do after the lab (bullet list).

## 2. Scenario
Business context: who needs what, and why.

## 3. Required Devices
Table: device, role, suggested image/model per platform, quantity.

## 4. Topology
Mermaid diagram with interface names and subnets on every link.

## 5. IP Addressing Table
Device | Interface | IPv4 | IPv6 (if used) | Description

## 6. VLAN Table
VLAN | Name | Subnet | Gateway | Ports  (or justification if N/A)

## 7. Configuration Files
Links to configs/initial/* and configs/final/* (and scripts/* for Windows).

## 8. Implementation Steps
Numbered tasks. Each task: goal, commands, short explanation.

## 9. Verification
Commands to run and what each proves.

## 10. Expected Output
Representative output for the key verification commands.

## 11. Troubleshooting Scenarios
At least two deliberately-introduced faults. For each: how to break it,
symptoms, diagnostic commands, root cause, fix.

## 12. Final Solution
Summary of the complete solution and links to the final configs.

## 13. Lessons Learned
Key takeaways and real-world notes.
````
