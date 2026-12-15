# Lab 17-06 — Model-Driven Controller: One Northbound API, RESTCONF and NETCONF Southbound, Measured Change Quality

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-17-06-model-driven-controller-restconf-netconf` |
| Track / Module | CCNA — [17 Automation and Programmability](../../README.md) |
| Level | 2 Intermediate — real-world controller workflow: model-driven southbound, validation, drift, measured impact |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | CML, GNS3, EVE-NG (2 × Catalyst 8000V, Ubuntu VM, VPCS) |
| Requirements | Cisco Catalyst 8000V 17.9+ with RESTCONF and NETCONF; Ubuntu VM with Python 3.10+, `requests`, `ncclient`, `defusedxml`, `PyYAML` (free); 4 licensed nodes — CML-Free only with an IOS XE image, see section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 6.1, 6.2, 6.3.a, 6.3.b; CCNA 200-301 v2.0 — 5.3 |
| Validation status | Static review — controller checked with `ruff` and offline `pytest` (simulated RESTCONF/NETCONF devices); not executed against Catalyst 8000V |

## 1. Objective

- Operate a controller whose **northbound** REST API stays the same while two devices use different **southbound** APIs:
  R1 is managed with **RESTCONF** (HTTPS, JSON) and R2 with **NETCONF** (SSH port 830, XML), both using the standard
  `ietf-interfaces` / `ietf-ip` YANG models.
- Capture and compare the two southbound encodings for the same intent, and discover device capabilities over each API.
- **Measure** automation's impact: the share of bad change requests stopped by validation, the change lead time per router,
  and the time to detect configuration drift.
- Trace a service address from the northbound API through the IOS XE **control plane** (IOSd, OSPF, RIB) into the
  **data plane** (CEF and the forwarding-plane processes), and identify the separate processes that implement each plane.

## 2. Scenario

The pilot from Lab 17-05 convinced management. The production design uses model-driven APIs, not CLI scraping: new
routers (R1) are integrated with RESTCONF, a second team already manages R2 with NETCONF. Application owners must only ever
see one API — the controller's northbound REST API.

Each application needs a **service address** (/32 on a loopback) on the router nearest to it. The service desk has queued
ten change requests in [requests/batch.json](requests/batch.json). Before approving the controller for production, the
change board wants three numbers:

| KPI | Question |
|---|---|
| K1 | What share of the ten requests would have been wrong on the network, and did the controller stop them before any device was touched? |
| K2 | How long does one service change take end-to-end by hand vs through the controller? |
| K3 | How long does it take to notice an unauthorised change made on the CLI? |

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | HQ router, RESTCONF-managed | Catalyst 8000V 17.9+ (4 GB RAM, 2 vCPU) | 1 |
| R2 | Data-centre router, NETCONF-managed | Catalyst 8000V 17.9+ | 1 |
| CTRL1 | Controller (`mdctl.py`) and northbound client | Ubuntu 22.04/24.04, Python 3.10+, `requests`, `ncclient`, `defusedxml`, `PyYAML`, `pytest` | 1 |
| PC1 | HQ user | VPCS or Alpine Linux | 1 |
| MGMT-SW | Management LAN | Unmanaged switch | 1 |

> **Requirements and licensing:** Catalyst 8000V is a CML reference platform image (CML Personal/Enterprise) and a free
> download with a Cisco account for GNS3/EVE-NG. `tools/cml_lab.py --profile free` substitutes IOL-XE, which has **no
> RESTCONF or NETCONF** — on CML-Free import the Catalyst 8000V image yourself or use the free Cisco DevNet always-on
> IOS XE sandbox for one of the routers (change `host` in `scripts/inventory.yaml` and use loopbacks the sandbox allows).
> All Python libraries are free. Without any IOS XE device, Tasks 2, 4 and 5 still work offline with `--sim`.

## 4. Topology

```mermaid
flowchart TB
    NB["Application owner / nb_client.py"] -->|"Northbound REST + JSON<br/>Bearer token, :8080"| CTRL1["CTRL1 Ubuntu 10.0.99.100<br/>mdctl.py"]
    CTRL1 --- SW["MGMT-SW 10.0.99.0/24"]
    SW ---|"RESTCONF HTTPS 443<br/>Gi1 10.0.99.21"| R1["R1 Cat8000V<br/>Lo0 10.0.0.1<br/>pool 10.1.0.0/16"]
    SW ---|"NETCONF SSH 830<br/>Gi1 10.0.99.22"| R2["R2 Cat8000V<br/>Lo0 10.0.0.2<br/>pool 10.2.0.0/16"]
    R1 ---|"Gi2 10.255.12.1/30 — Gi2 10.255.12.2/30<br/>OSPF area 0"| R2
    R1 ---|"Gi3 10.0.10.1/24"| PC1["PC1 10.0.10.10"]
```

```mermaid
sequenceDiagram
    participant A as nb_client (northbound)
    participant C as mdctl
    participant R1 as R1 (RESTCONF)
    participant R2 as R2 (NETCONF)
    A->>C: PUT /api/v1/services/WEB {"device":"R2",...}
    C-->>A: 201 Created (or 422 + reasons)
    A->>C: POST /api/v1/deployments {"dry_run":false}
    C->>R1: GET /restconf/data/ietf-interfaces:interfaces
    C->>R1: PUT .../interface=Loopback210 (JSON)
    C->>R2: <get-config> running, subtree ietf-interfaces
    C->>R2: <edit-config> running (XML, nc:operation="replace")
    C-->>A: 201 per-device result + seconds
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | GigabitEthernet1 | 10.0.99.21/24 | Management, RESTCONF (not in OSPF) |
| R1 | GigabitEthernet2 | 10.255.12.1/30 | Link to R2, OSPF |
| R1 | GigabitEthernet3 | 10.0.10.1/24 | HQ LAN (passive) |
| R1 | Loopback0 | 10.0.0.1/32 | Router ID |
| R1 | Loopback210, Loopback212 | 10.1.10.53/32, 10.1.10.123/32 | Services DNS, NTP (controller) |
| R2 | GigabitEthernet1 | 10.0.99.22/24 | Management, NETCONF |
| R2 | GigabitEthernet2 | 10.255.12.2/30 | Link to R1, OSPF |
| R2 | Loopback0 | 10.0.0.2/32 | Router ID |
| R2 | Loopback230, Loopback232 | 10.2.30.1/32, 10.2.30.10/32 | Services WEB, AUTH (controller) |
| CTRL1 | ens3 | 10.0.99.100/24 | Controller |
| PC1 | eth0 | 10.0.10.10/24, GW 10.0.10.1 | HQ user |

Controller rules (from [scripts/inventory.yaml](scripts/inventory.yaml)): R1 owns 10.1.0.0/16, R2 owns 10.2.0.0/16, and
Loopback200–Loopback299 are reserved for the controller. Each router's OSPF `network` statement covers exactly its pool.

## 6. VLAN Table

Not applicable — routed interfaces and one unmanaged management segment; no VLANs.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg), [configs/initial/R2.cfg](configs/initial/R2.cfg) | Baseline: OSPF, RESTCONF, NETCONF, no services (start here) |
| [configs/final/R1.cfg](configs/final/R1.cfg), [configs/final/R2.cfg](configs/final/R2.cfg) | After the accepted requests are deployed |
| [scripts/mdctl.py](scripts/mdctl.py) | Controller: northbound API, RESTCONF/NETCONF/simulated drivers |
| [scripts/md_core.py](scripts/md_core.py) | Offline logic: validation, JSON and XML rendering, normalisation, diff |
| [scripts/nb_client.py](scripts/nb_client.py) | Northbound client: `batch`, `deploy`, `compliance` |
| [scripts/inventory.yaml](scripts/inventory.yaml) | Devices, southbound API per device, pools |
| [requests/batch.json](requests/batch.json) | Ten queued change requests |
| [tests/test_md_core.py](tests/test_md_core.py), [tests/test_mdctl_api.py](tests/test_mdctl_api.py) | Offline tests |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build and check the southbound services on the routers.** Load the initial configs, run
`crypto key generate rsa modulus 2048`, wait 1–2 minutes for the programmability processes, then on each router:

```text
R1# show platform software yang-management process
R1# show netconf-yang datastores
R1# show ip ospf neighbor
```

All processes must be `Running`; the NETCONF datastore list shows `running`. On CTRL1 (address 10.0.99.100/24):

```bash
python3 -m venv .venv && . .venv/bin/activate
pip install requests ncclient defusedxml PyYAML pytest
python3 -m pytest -q tests                       # offline: 5 passed
export SB_USER=netadmin; read -rs SB_PASSWORD && export SB_PASSWORD
export SB_VERIFY=false SB_HOSTKEY_VERIFY=false   # lab shortcut; see Task 8 for proper trust
```

**Task 2 — Discover capabilities over each southbound API.**

```bash
curl -s -k -u "$SB_USER:$SB_PASSWORD" -H 'Accept: application/yang-data+json' \
  https://10.0.99.21/restconf/data/ietf-yang-library:modules-state | python3 -c \
  'import json,sys; m=json.load(sys.stdin)["ietf-yang-library:modules-state"]["module"]; print(len(m), "modules"); print([x["name"] for x in m if x["name"].startswith("ietf-i")])'
python3 - <<'EOF'
import os
from ncclient import manager
with manager.connect(host="10.0.99.22", port=830, username=os.environ["SB_USER"], password=os.environ["SB_PASSWORD"],
                     hostkey_verify=False, device_params={"name": "iosxe"}) as m:
    caps = list(m.server_capabilities)
    print(len(caps), "capabilities")
    print([c for c in caps if "writable-running" in c or "candidate" in c or "ietf-interfaces" in c])
EOF
```

Both APIs advertise the same YANG models; RESTCONF lists them in the YANG library resource, NETCONF in the `<hello>`.
Record which NETCONF capabilities R2 announces (`:writable-running` is why mdctl can edit `running` directly).

**Task 3 — Start the controller (southbound: R1 RESTCONF, R2 NETCONF).**

```bash
export CONTROLLER_TOKEN="$(python3 -c 'import secrets; print(secrets.token_urlsafe(24))')"
python3 scripts/mdctl.py --bind 10.0.99.100 --port 8080 &        # or in a tmux pane
export MDCTL_URL=http://10.0.99.100:8080/api/v1
python3 scripts/nb_client.py compliance; echo "exit=$?"          # compliant, exit 0 (no services yet)
```

**Task 4 — K1: submit the change batch through the northbound API.**

```bash
python3 scripts/nb_client.py batch requests/batch.json
```

Six of ten requests are rejected with HTTP **422** and a reason; nothing has been sent to any router yet. Copy the result
into this table and decide, for each rejected request, what would have happened if an engineer had typed it on the CLI:

| Ticket | Controller reason | On the CLI, IOS would… | Impact if applied by hand |
|---|---|---|---|
| CHG-603 | Loopback230 already used by WEB | accept — overwrite WEB's address | Outage of WEB |
| CHG-604 | 10.2.40.25 outside R1's pool | accept | Silent: R1's OSPF does not advertise it, service unreachable |
| CHG-606 | name `Backup` violates naming | (n/a) | Inconsistent inventory |
| CHG-607 | Loopback150 outside 200–299 | accept | Collides with numbers other teams use |
| CHG-608 | 10.2.30.1 already used | reject (overlap) | Detected, but only during the change window |
| CHG-609 | unknown device R3 | (n/a) | Ticket stuck / wrong router chosen |

K1 = rejected / total, and how many of those IOS itself would have caught.

**Task 5 — Plan, deploy and compare the two encodings.**

```bash
python3 scripts/nb_client.py deploy --dry-run       # status "drift", operations per device, nothing changed
python3 scripts/nb_client.py deploy                 # status "applied", per-device "seconds"
python3 scripts/nb_client.py deploy                 # status "compliant": idempotent
```

The deploy output contains `"southbound": "restconf"` for R1 and `"netconf"` for R2. To see the exact payloads, run a
second controller offline: `python3 scripts/mdctl.py --sim --port 8081` and point `MDCTL_URL` at it, repeat Tasks 4–5,
and compare the JSON `PUT` lines with the XML `<edit-config>` in its output. Note in your own words: same YANG model,
different transport (HTTPS vs SSH), encoding (JSON vs XML) and operation style (one HTTP request per resource vs one
`<edit-config>` per device).

On the routers confirm the result and who made it:

```text
R1# show running-config | section Loopback21
R1# show logging | include CONFIG|restconf|netconf
R2# show netconf-yang sessions
R2# show running-config | section Loopback23
```

**Task 6 — K2: change lead time, manual vs controller.** Delete the service AUTH (`curl -s -X DELETE -H
"Authorization: Bearer $CONTROLLER_TOKEN" $MDCTL_URL/services/AUTH`) and deploy, so it disappears from R2. Now add it back
**by hand** with a stopwatch, following a realistic procedure: check the address is unused on both routers
(`show ip interface brief | include 10.2.30.10`), configure the loopback on R2 with the exact description
`SERVICE AUTH - managed by mdctl`, verify on R1 `show ip route 10.2.30.10`, save. Then remove it again by hand and repeat
through the controller (`PUT /services/AUTH`, `deploy`) and note the per-device `seconds` plus your own time for the two
commands. Record both lead times (K2).

**Task 7 — K3: drift detection and remediation.** Make an unauthorised change on R1:

```text
R1(config)# interface Loopback210
R1(config-if)# ip address 10.1.10.54 255.255.255.255
```

Run `python3 scripts/nb_client.py compliance; echo "exit=$?"` — exit **2**, operation `update` with the `was` value.
Schedule it (`watch -n 60 python3 scripts/nb_client.py compliance` or a cron entry) and note the worst-case detection time
(K3 = polling interval). Remediate with `nb_client.py deploy`, which restores 10.1.10.53.

**Task 8 — Trace the planes on IOS XE.** After WEB (10.2.30.1) is deployed on R2:

```text
R1# show ip ospf database router 10.0.0.2          ! control plane: R2 advertises the new /32 stub
R1# show ip route 10.2.30.1                        ! RIB entry built by OSPF in IOSd
R1# show ip cef 10.2.30.1 detail                   ! CEF entry (IOSd view)
R1# show platform software ip fp active cef summary            ! forwarding-plane view of the same table
R1# show processes cpu platform sorted | include iosd|fman|ucode|PPE
PC1> ping 10.2.30.1
```

On IOS XE the control plane runs in the IOSd process (OSPF, RIB, CEF table building); the forwarding manager (`fman_rp`,
`fman_fp`) programs the forwarding plane, and the packet-processing engine (`ucode_pkt_PPE0` on Catalyst 8000V) forwards
packets. Process names and the `show platform software ip fp ...` output vary by release — the point is that RIB, FIB and
packet forwarding are separate components. Then `R2(config)# router ospf 1` → `shutdown` for 30 s: the route disappears from
R1's RIB and the forwarding plane, PC1's pings fail — while the controller still reports R2 **compliant**, because its
intent (the loopback) is intact. `no shutdown` restores forwarding.

**Task 9 — Trust and production hardening (discussion with one change).** Replace the lab shortcuts: export R1's
self-signed certificate (`show crypto pki certificates verbose`, or the trustpoint's PEM via `crypto pki export`) to
`router.pem` and set `SB_VERIFY=$PWD/router.pem`; add R2's host key to `~/.ssh/known_hosts`
(`ssh-keyscan -p 830 10.0.99.22 >> ~/.ssh/known_hosts`) and set `SB_HOSTKEY_VERIFY=true`. Redeploy to prove it still works.

**Task 10 — Write the evaluation.** One paragraph for the change board with K1, K2, K3, the difference between the two
southbound APIs, and one limitation you observed (for example: the controller's compliance only covers what its intent
models, as Task 8 showed).

## 9. Verification

| # | Check | Proves |
|---|---|---|
| 1 | `python3 -m pytest -q tests` → `5 passed` | Validation, both encodings and diff work offline |
| 2 | `show platform software yang-management process`, `show netconf-yang datastores` | RESTCONF/NETCONF services running |
| 3 | YANG library module count (RESTCONF) and `server_capabilities` (NETCONF) | Capability discovery on both southbound APIs |
| 4 | `nb_client.py batch` → 4 accepted, 6 rejected with 422 | K1: validation before any device change |
| 5 | `deploy --dry-run` → `drift`; `deploy` → `applied`; again → `compliant` | Plan, change, idempotency across both APIs |
| 6 | R1/R2 `show running-config \| section Loopback2` → services with `managed by mdctl` | Southbound pushes reached the devices |
| 7 | Manual vs controller lead time recorded | K2 |
| 8 | Out-of-band change → `compliance` exit 2 with `update`; `deploy` restores | K3 and remediation |
| 9 | R1 `show ip route 10.2.30.1` → `O 10.2.30.1/32 [110/2]`, `show ip cef 10.2.30.1`, PC1 ping | Intent → control plane → data plane |
| 10 | `show processes cpu platform sorted` shows IOSd, fman and PPE processes | Control and data plane are separate components on IOS XE |

## 10. Expected Output

Representative output; timings and process lists differ.

```text
$ python3 scripts/nb_client.py batch requests/batch.json
CHG-601  WEB        HTTP 201  ACCEPTED
CHG-602  DNS        HTTP 201  ACCEPTED
CHG-603  API        HTTP 422  REJECTED Loopback230 on R2 is already used by service WEB
CHG-604  MAIL       HTTP 422  REJECTED 'address' 10.2.40.25 is outside R1's service pool 10.1.0.0/16
CHG-605  NTP        HTTP 201  ACCEPTED
CHG-606  Backup     HTTP 422  REJECTED name must be 1-16 upper-case letters, digits or '-', starting with a letter
CHG-607  LOG        HTTP 422  REJECTED 'loopback' must be an integer 200-299 (range reserved for the controller)
CHG-608  WEB2       HTTP 422  REJECTED 'address' 10.2.30.1 is already used by service WEB
CHG-609  CACHE      HTTP 422  REJECTED unknown device 'R3'
CHG-610  AUTH       HTTP 201  ACCEPTED

10 request(s): 4 accepted, 6 rejected before any device was touched (60% caught by validation)
```

```text
$ python3 scripts/nb_client.py deploy
HTTP 201
{
  "dry_run": false,
  "devices": {
    "R1": {
      "southbound": "restconf",
      "operations": [{"op": "create", "interface": "Loopback210", "description": "SERVICE DNS - managed by mdctl", "ipv4": "10.1.10.53/32"}, ...],
      "status": "applied",
      "log": ["PUT Loopback210 -> HTTP 201", "PUT Loopback212 -> HTTP 201"],
      "seconds": 1.84
    },
    "R2": {
      "southbound": "netconf",
      "status": "applied",
      "log": ["edit-config (2 operation(s)) -> <ok/>"],
      "seconds": 2.37
    }
  }
}
```

```text
[sim netconf] <edit-config><target><running/></target><config xmlns="urn:ietf:params:xml:ns:netconf:base:1.0" ...>
  <interfaces xmlns="urn:ietf:params:xml:ns:yang:ietf-interfaces"><interface nc:operation="replace"><name>Loopback230</name>...
[sim restconf] PUT /restconf/data/ietf-interfaces:interfaces/interface=Loopback210 {"ietf-interfaces:interface": {"name": "Loopback210", ...}}
```

```text
R1# show ip route 10.2.30.1
Routing entry for 10.2.30.1/32
  Known via "ospf 1", distance 110, metric 2, type intra area
  Last update from 10.255.12.2 on GigabitEthernet2, 00:01:12 ago
```

## 11. Troubleshooting Scenarios

**Fault A — R1 deploys fail with HTTP 401/403, R2 succeeds**

- *Break it:* on R1 `no aaa authorization exec default local`.
- *Symptoms:* R1 `status: failed`, error `403 Client Error: Forbidden` (or 401 on some releases); R2 unaffected.
- *Diagnose:* the northbound call returned 201 — the failure is per device in the southbound part. `curl -k -u ...` to R1's
  RESTCONF root reproduces it.
- *Fix:* restore `aaa authorization exec default local`. Lesson: one device's southbound failure must not hide the others,
  which is why mdctl reports per device.

**Fault B — NETCONF session refused on R2**

- *Break it:* on R2 `no netconf-yang`.
- *Symptoms:* R2 `failed` with a connection error to port 830; RESTCONF-managed R1 still works.
- *Diagnose:* `nc -vz 10.0.99.22 830` from CTRL1; R2 `show platform software yang-management process`.
- *Fix:* `netconf-yang`, wait for the processes to start, `deploy` again — the plan still contains the missing operations.

**Fault C — Accepted service is not reachable**

- *Break it:* change R2's pool in `inventory.yaml` to `10.3.0.0/16`, restart mdctl, add service `TEST` 10.3.1.1 on R2, deploy.
- *Symptoms:* the controller reports `applied` and `compliant`, but R1 has no route to 10.3.1.1.
- *Root cause:* the controller's validation rules (pool) no longer match the network design (R2's OSPF `network 10.2.0.0
  0.0.255.255`). Validation is only as good as the model of the network behind it.
- *Fix:* restore the pool, delete `TEST`, deploy.

**Fault D — The controller loses track of a service it created**

- *Break it:* on R2 `interface Loopback230` → `description SERVICE WEB - Managed by mdctl` (capital M).
- *Symptoms:* `compliance` exits 2 and plans `create Loopback230` although the loopback exists with the right address.
- *Root cause:* mdctl recognises its interfaces by the exact tag `managed by mdctl` in the description; the manual edit broke
  the match, so the controller sees an unmanaged interface and a missing service. Ownership marked on the device is fragile
  when people also edit devices by hand.
- *Fix:* `deploy` — the NETCONF `nc:operation="replace"` rewrites the whole interface including the description. Production
  controllers track ownership in their own database instead of on the device.

## 12. Final Solution

- Services DNS and NTP on R1 (RESTCONF), WEB and AUTH on R2 (NETCONF) — see [R1](configs/final/R1.cfg) and [R2](configs/final/R2.cfg).
- `nb_client.py compliance` → exit 0; a second deploy → `compliant` on both routers; PC1 reaches 10.2.30.1 and 10.2.30.10.
- Evaluation with K1 = 60 % of requests stopped by validation (at least 4 of the 6 would have been accepted by IOS), K2 and
  K3 from your measurements.

## 13. Lessons Learned

- A controller's northbound API hides southbound differences: application owners used one REST API while two different
  model-driven protocols did the work underneath.
- RESTCONF and NETCONF share YANG models but differ in transport, encoding and operation granularity; normalising both into
  one model keeps the controller logic simple and testable.
- Automation's biggest measurable gain here is **quality**: invalid requests are stopped before a change window, and drift
  is detected in one polling interval instead of at the next audit.
- Control plane (IOSd, OSPF, RIB) and data plane (FIB in the forwarding plane, packet engine) are separate components; a
  controller that manages configuration does not prove the data plane works — verify forwarding separately.

### References

- RFC 8040 — RESTCONF: <https://www.rfc-editor.org/rfc/rfc8040>
- RFC 6241 — NETCONF: <https://www.rfc-editor.org/rfc/rfc6241>
- RFC 8343 / RFC 8344 — interfaces and IP YANG models: <https://www.rfc-editor.org/rfc/rfc8343>
- ncclient: <https://ncclient.readthedocs.io/>
- Cisco IOS XE Programmability Configuration Guide: <https://www.cisco.com/c/en/us/support/ios-nx-os-software/ios-xe-17/products-installation-and-configuration-guides-list.html>

## 14. Cleanup and Reset

1. **Services:** delete every service through the API (`curl -X DELETE ... $MDCTL_URL/services/<NAME>`) and `deploy` —
   the controller removes its loopbacks with RESTCONF `DELETE` and NETCONF `nc:operation="delete"`.
2. **Controller:** stop `mdctl.py` (`kill %1` or Ctrl+C); `unset CONTROLLER_TOKEN MDCTL_URL SB_USER SB_PASSWORD SB_VERIFY SB_HOSTKEY_VERIFY`;
   remove `router.pem` and the R2 line from `~/.ssh/known_hosts` (`ssh-keygen -R "[10.0.99.22]:830"`); `deactivate; rm -rf .venv`.
3. **Routers:** `write erase` and `reload`, then load `configs/initial` again — or wipe and delete the CML lab / GNS3 project.
4. **DevNet sandbox:** if used, delete the loopbacks you created and release the reservation.
