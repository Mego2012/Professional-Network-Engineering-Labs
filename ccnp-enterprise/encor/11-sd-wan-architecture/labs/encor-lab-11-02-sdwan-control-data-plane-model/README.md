# Lab 11-02 — SD-WAN Control and Data Plane Model: Identifiers, Control Connections, TLOCs and the BFD Mesh

**Scope:** Exam — ENCOR 350-401 v1.2 (1.2.a SD-WAN control and data plane elements; 1.2.b benefits and limitations)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-11-02-sdwan-control-data-plane-model` |
| Track / Module | CCNP ENCOR — [11 SD-WAN Architecture](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level`) |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | Any workstation with Python 3; optional Cisco DevNet Catalyst SD-WAN sandbox |
| Requirements | Python 3.9+ and PyYAML (free). Optional: DevNet SD-WAN sandbox (free reservation). Cat8000v in controller mode only works inside a fabric with controllers — no free emulator provides one |
| Exam mapping | ENCOR 350-401 v1.2 — 1.2.a, 1.2.b |
| Validation status | Static review — the Python model was run against the provided YAML; the reference config was checked by `tools/lint_configs.py`, not loaded on a device |

> **Honest scope statement.** Catalyst SD-WAN controllers (Manager, Validator, Controller) are
> licensed products with no free emulator image. This lab makes the control and data planes
> *practical* without them: you describe an overlay as data, repair it, predict its control
> connections and tunnel mesh by hand, confirm with a Python model of documented default behaviour,
> and interpret representative `show sdwan` output. The optional DevNet sandbox lets you compare
> the model with a live fabric.

## 1. Objective

- Classify every SD-WAN component and protocol by plane (orchestration, management, control, data).
- Repair the overlay identifiers that stop a fabric from forming: organization name, system IP,
  site ID, colour.
- Predict control connections and OMP peers per edge from `max-control-connections` and the number of Controllers.
- Predict the IPsec/BFD tunnel mesh from TLOCs, colours, `restrict` and site IDs, for full mesh and
  hub-and-spoke.
- Interpret `show sdwan control connections`, `show sdwan omp tlocs` and `show sdwan bfd sessions`.
- Quantify one benefit (automatic mesh at scale) and two limitations (controller dependency, tunnel scale).

## 2. Scenario

A retailer is replacing a hub-and-spoke DMVPN with Catalyst SD-WAN. Before the pilot, the
architecture board wants proof that the design team understands what the overlay will build: how
many control sessions each edge opens, how many tunnels each branch router must hold and what
happens if both Controllers are lost. The design team has written the overlay as YAML; it contains
errors. You fix it, predict, verify and brief the board.

## 3. Required Devices

| Device | Role | Image / tool | Free option | Qty |
|---|---|---|---|---|
| WS1 | Runs the model | Linux/macOS/Windows, Python 3.9+, PyYAML (`pip install pyyaml`) | Yes | 1 |
| BR1-EDGE1 | Reference controller-mode bootstrap (read, optionally load in a sandbox) | Cat8000v 17.9+ controller mode | DevNet sandbox only | 0–1 |
| Controllers | Manager / Validator / Controller | Catalyst SD-WAN 20.x | DevNet sandbox only | 0 |

## 4. Topology

The logical overlay described by [scripts/overlay.yaml](scripts/overlay.yaml):

```mermaid
flowchart TB
    VAL["Validator 192.0.2.10"]
    MGR["Manager<br/>sys-ip 10.255.255.100"]
    C1["Controller vSmart-1<br/>10.255.255.101"]
    C2["Controller vSmart-2<br/>10.255.255.102"]
    subgraph HQ["Site 100"]
      H1["HQ-EDGE1 10.255.255.1<br/>mpls 100.64.0.1 (restrict)<br/>biz-internet 203.0.113.2"]
      H2["HQ-EDGE2 10.255.255.2<br/>mpls 100.64.0.9 (restrict)<br/>biz-internet 203.0.113.6"]
    end
    subgraph B1["Site 1"]
      E1["BR1-EDGE1 10.255.255.11<br/>mpls 100.64.0.5 (restrict)<br/>biz-internet 198.51.100.2"]
    end
    subgraph B2["Site 2"]
      E2["BR2-EDGE1 10.255.255.12<br/>biz-internet 198.51.100.6<br/>lte 198.51.100.10"]
    end
    C1 -. "OMP (DTLS)" .- H1 & H2 & E1 & E2
    C2 -. "OMP (DTLS)" .- H1 & H2 & E1 & E2
    H1 == "IPsec + BFD" === E1
    H1 == "IPsec + BFD" === E2
    E1 == "IPsec + BFD" === E2
```

## 5. IP Addressing Table

| Device | System IP | Site ID | TLOC colour → transport address |
|---|---|---|---|
| Validator | — | — | 192.0.2.10 |
| Manager vManage-1 | 10.255.255.100 | — | — |
| Controller vSmart-1 / vSmart-2 | 10.255.255.101 / .102 | — | — |
| HQ-EDGE1 | 10.255.255.1 | 100 | mpls 100.64.0.1 (restrict), biz-internet 203.0.113.2 |
| HQ-EDGE2 | 10.255.255.2 | 100 | mpls 100.64.0.9 (restrict), biz-internet 203.0.113.6 |
| BR1-EDGE1 | 10.255.255.11 | 1 | mpls 100.64.0.5 (restrict), biz-internet 198.51.100.2; service VPN 10 LAN 10.1.10.1/24 |
| BR2-EDGE1 | 10.255.255.12 | 2 | biz-internet 198.51.100.6, lte 198.51.100.10 |

## 6. VLAN Table

Not applicable — segmentation in SD-WAN is by VPN (VRF): VPN 0 transport, VPN 512 management,
VPN 10 corporate service VPN in the reference config. No 802.1Q tagging is used.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/overlay-initial.yaml](scripts/overlay-initial.yaml) | Starting overlay description with four errors |
| [scripts/overlay.yaml](scripts/overlay.yaml) | Repaired overlay (solution) |
| [scripts/overlay_check.py](scripts/overlay_check.py) | Validator and control/data plane model |
| [configs/final/BR1-EDGE1.cfg](configs/final/BR1-EDGE1.cfg) | Controller-mode bootstrap of BR1-EDGE1 matching the YAML |

## 8. Implementation Steps

### Task 1 — Classify the elements by plane

Copy and complete this table *without* looking at the module README; then check against it.

| Element | Plane | Transport / port | Function in one line |
|---|---|---|---|
| Validator (vBond) | | DTLS UDP 12346 | |
| Manager (vManage) | | NETCONF over DTLS/TLS | |
| Controller (vSmart) | | OMP over DTLS/TLS | |
| WAN Edge | | IPsec ESP in UDP | |
| OMP | | — | |
| BFD | | inside each IPsec tunnel | |
| TLOC | | — | |

### Task 2 — Run the model on the initial overlay

```bash
cd scripts
python3 -m pip install --user pyyaml
python3 overlay_check.py overlay-initial.yaml
```

The checker prints `VALIDATION: FAIL` and four findings. For each one write what a real fabric
would show (which `show sdwan control connections` / `local-properties` symptom) — answers in section 10.

### Task 3 — Repair the overlay

Edit a copy of `overlay-initial.yaml` until the checker reports `VALIDATION: OK`. Rules you must
respect: organization name identical everywhere (it is in the certificate), one system IP per
device, one TLOC per colour per edge, colours from the fixed list, and HQ-EDGE2's MPLS transport
must stay `restrict`. Compare your file with `overlay.yaml`.

### Task 4 — Predict the control plane by hand

For each edge compute: control connections to Controllers = min(`max-control-connections`,
number of Controllers) × number of TLOCs; one connection to the Manager; OMP peers = number of
Controllers (capped by `max-omp-sessions`). Write the numbers down, then run:

```bash
python3 overlay_check.py overlay.yaml
```

### Task 5 — Predict the data plane by hand

For every pair of edges in **different** sites, list the TLOC pairs that will form a tunnel:
a `restrict` TLOC only pairs with the same colour; unrestricted colours try every remote TLOC.
Count tunnels and BFD sessions per edge. Compare with the `DATA PLANE` section of the output.

Then model a hub-and-spoke control policy (spokes only receive the HQ TLOCs):

```bash
python3 overlay_check.py overlay.yaml --hub-site 100
```

Explain which tunnels disappear and what that means for BR1↔BR2 traffic (it now hairpins through HQ).

### Task 6 — Interpret representative device output

Read the outputs in section 10 (captured from BR1-EDGE1 in a fabric matching this YAML) and answer:

1. How many control connections are `up`, to which peer types, over which colours?
2. Why does BR1-EDGE1 have **no** tunnel from its `mpls` TLOC to BR2-EDGE1?
3. Which BFD session would you inspect if users at BR1 complained about BR2 calls only over LTE?
4. What field proves the Validator session was transient?

If you have the DevNet sandbox, run the same commands on a sandbox edge and compare with the model.

### Task 7 — Quantify benefits and limitations for the board

```bash
python3 overlay_check.py overlay.yaml --scale 40
```

Write a five-line briefing that uses the numbers:

- **Benefit:** the mesh (`full mesh` count) is built and keyed automatically from OMP; with DMVPN
  each spoke would need NHRP/IKE configuration and per-peer troubleshooting.
- **Limitation 1 (scale):** a full mesh of 40 dual-transport branches is 1560 tunnels, each with BFD —
  small branch routers have tunnel/BFD limits, so large designs use hub-and-spoke or regional meshes (160 tunnels).
- **Limitation 2 (controller dependency):** if both Controllers fail, edges keep forwarding on the
  last OMP state only for the graceful-restart timer (43 200 s = 12 h by default in the reference
  config); no new routes, TLOCs or keys are learned until a Controller returns.

## 9. Verification

| Check | Pass criterion |
|---|---|
| `python3 overlay_check.py overlay-initial.yaml` | Exit code 1 with exactly the four findings explained |
| `python3 overlay_check.py <your file>` | `VALIDATION: OK`, exit code 0 |
| Control plane table | Your hand numbers match: 4 controller connections, 1 Manager connection, 2 OMP peers per edge |
| Data plane, full mesh | 10 tunnels; BFD per edge HQ-EDGE1 4, HQ-EDGE2 4, BR1-EDGE1 6, BR2-EDGE1 6 |
| Data plane, hub-and-spoke | 8 tunnels; BR1↔BR2 tunnels absent |
| Task 6 answers | Match the key in section 10 |
| Briefing | Contains one benefit and two limitations with the numbers from `--scale 40` |
| Reference config | `system-ip`, `site-id`, `organization-name`, colours and `restrict` in BR1-EDGE1.cfg equal the YAML |

## 10. Expected Output

Initial file (Task 2):

```text
VALIDATION: FAIL
  - HQ-EDGE2: color 'biz-internet' used on more than one TLOC (a TLOC is system-ip + color + encap)
  - BR1-EDGE1: organization 'ACADEMY_LAB' != overlay 'ACADEMY-LAB' (certificate check fails, control connections stay down)
  - BR2-EDGE1: system_ip 10.255.255.11 duplicates BR1-EDGE1
  - BR2-EDGE1: unknown color 'internet'
```

Real-fabric symptoms: org mismatch → control connections stuck in `challenge`/`connect` with an
organization-name error in `show sdwan control connection-history`; duplicate system IP → the second
device is refused (`DUPSYSIPDEL`-style error, connections flap); duplicate colour → the second tunnel
interface is rejected at commit; unknown colour → configuration rejected.

Repaired file (Tasks 4–5):

```text
VALIDATION: OK

CONTROL PLANE (per edge)
  edge         to-controllers to-manager omp-peers
  HQ-EDGE1                  4          1         2
  ...
DATA PLANE: full mesh: 10 edge-to-edge IPsec tunnels (one BFD session each, seen at both ends)
  HQ-EDGE1:mpls           <-> BR1-EDGE1:mpls
  HQ-EDGE1:biz-internet   <-> BR1-EDGE1:biz-internet
  ...
  BFD sessions per edge: HQ-EDGE1=4, HQ-EDGE2=4, BR1-EDGE1=6, BR2-EDGE1=6
```

Representative BR1-EDGE1 output for Task 6 (values vary):

```text
BR1-EDGE1# show sdwan control connections
                                                         PEER                   PEER
PEER    PEER  PEER            SITE  DOMAIN PEER          PRIV  PEER             PUB
TYPE    PROT  SYSTEM IP       ID    ID     PRIVATE IP    PORT  PUBLIC IP        PORT  LOCAL COLOR   STATE UPTIME
-------------------------------------------------------------------------------------------------------------------
vsmart  dtls  10.255.255.101  1000  1      192.0.2.21    12346 192.0.2.21       12346 mpls          up    0:02:11:05
vsmart  dtls  10.255.255.102  1000  1      192.0.2.22    12346 192.0.2.22       12346 mpls          up    0:02:11:04
vsmart  dtls  10.255.255.101  1000  1      192.0.2.21    12346 192.0.2.21       12346 biz-internet  up    0:02:11:06
vsmart  dtls  10.255.255.102  1000  1      192.0.2.22    12346 192.0.2.22       12346 biz-internet  up    0:02:11:05
vmanage dtls  10.255.255.100  1000  0      192.0.2.20    12346 192.0.2.20       12346 biz-internet  up    0:02:11:07

BR1-EDGE1# show sdwan bfd sessions
                                      SOURCE TLOC      REMOTE TLOC                       DST PUBLIC      DST PUBLIC
SYSTEM IP        SITE ID  STATE       COLOR            COLOR            SOURCE IP        IP              PORT    ENCAP  MULTIPLIER  TX INTERVAL(msec)
10.255.255.1     100      up          mpls             mpls             100.64.0.5       100.64.0.1      12346   ipsec  7           1000
10.255.255.1     100      up          biz-internet     biz-internet     198.51.100.2     203.0.113.2     12346   ipsec  7           1000
10.255.255.2     100      up          mpls             mpls             100.64.0.5       100.64.0.9      12346   ipsec  7           1000
10.255.255.2     100      up          biz-internet     biz-internet     198.51.100.2     203.0.113.6     12346   ipsec  7           1000
10.255.255.12    2        up          biz-internet     biz-internet     198.51.100.2     198.51.100.6    12346   ipsec  7           1000
10.255.255.12    2        up          biz-internet     lte              198.51.100.2     198.51.100.10   12346   ipsec  7           1000
```

Task 6 key: (1) five, four to Controllers (two per colour) and one to the Manager; (2) BR1's mpls
TLOC is `restrict` and BR2 has no mpls TLOC; (3) the `biz-internet → lte` session to 10.255.255.12;
(4) no `vbond` row remains — edges drop the Validator session after learning the Controllers.

## 11. Troubleshooting Scenarios

**Scenario A — remove `restrict`.** In your YAML delete `restrict: true` from BR1-EDGE1's mpls
TLOC and re-run. Symptom: the model now predicts mpls↔biz-internet and mpls↔lte tunnels. In a real
fabric these sessions stay `down` (an MPLS-only address cannot reach Internet TLOCs), creating BFD
noise and alarms. Root cause: private transport without `restrict`. Fix: restore `restrict` (or use
a control policy).

**Scenario B — one Controller only.** Delete `vSmart-2` and re-run. Symptom: control connections
per edge fall to 2 and OMP peers to 1. Discuss the limitation: a single Controller is a single point
of failure for route/key updates; the data plane survives only for the graceful-restart timer.

**Scenario C — two edges in the same site.** Change BR2-EDGE1 `site_id` to 1. Symptom: BR1↔BR2
tunnels disappear (same-site suppression). Root cause: site ID copied from a template. Fix: unique
site ID per physical site.

## 12. Final Solution

[scripts/overlay.yaml](scripts/overlay.yaml) is the repaired overlay; the model output above is the
expected prediction. [configs/final/BR1-EDGE1.cfg](configs/final/BR1-EDGE1.cfg) shows the same
identifiers as controller-mode CLI: `system` block (system IP, site ID, organization, Validator), one
`tunnel mode sdwan` interface per transport, `color mpls restrict` and `color biz-internet`, and OMP
with graceful restart.

## 13. Lessons Learned

- The Validator, Manager and Controller never forward user traffic; only edges are in the data plane.
- Control connections scale with TLOCs × Controllers; OMP peers scale with Controllers only.
- A TLOC is system IP + colour + encapsulation — colours must be unique per edge.
- `restrict` and site ID decide the mesh; control policy (hub-and-spoke) reduces it further.
- SD-WAN's automation benefit is real at scale, but so are its limits: tunnel/BFD counts and the
  dependence on Controllers for anything new.

> **ملاحظة:** الـ Controller (vSmart) لا يمرر حركة المستخدمين؛ هو يوزع مسارات OMP والـ TLOCs والمفاتيح، بينما الأنفاق و BFD تكون مباشرة بين أجهزة الـ WAN Edge.

## 14. Cleanup and Reset

1. Delete your working copy of the YAML or reset it with `cp overlay-initial.yaml my-overlay.yaml`.
2. Remove PyYAML if you installed it only for this lab: `python3 -m pip uninstall pyyaml`.
3. If you used the DevNet sandbox, remove any device template or configuration group you attached and release the reservation.
