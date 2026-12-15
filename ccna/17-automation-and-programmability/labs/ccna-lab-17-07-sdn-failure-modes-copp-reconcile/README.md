# Lab 17-07 — SDN Under Failure: Closed-Loop Reconciliation, Headless Forwarding, CoPP and OpenFlow

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-17-07-sdn-failure-modes-copp-reconcile` |
| Track / Module | CCNA — [17 Automation and Programmability](../../README.md) |
| Level | 3 Advanced — failure handling and multi-fault troubleshooting of a controller-based network |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | CML, GNS3, EVE-NG (2 × IOSv, Ubuntu VM, VPCS); optional Mininet + Open vSwitch on the Ubuntu VM |
| Requirements | Cisco IOSv 15.9, Ubuntu VM with Python 3.10+, PyYAML, Netmiko (free); optional Mininet and Open vSwitch (free); 4 licensed nodes, fits CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 6.2, 6.3.a, 6.3.b; CCNA 200-301 v2.0 — 5.3 |
| Validation status | Static review — reconciler checked with `ruff` and offline `pytest` (simulated southbound); not executed against IOSv; Mininet steps not executed |

## 1. Objective

- Run a **closed-loop reconciler** (observe → compare → act → verify) that keeps two routers at a desired state, and read
  its per-device state machine: `IN_SYNC`, `DRIFTED`, `UNREACHABLE` (exponential backoff), `AUTH_FAILED`, `QUARANTINED`,
  `MAINTENANCE`.
- Prove three separations under failure: controller vs data plane (controller down → forwarding continues), management
  plane vs data plane (management link down → device unmanaged but forwarding), control plane vs data plane (CoPP polices
  traffic *to* the router without touching traffic *through* it).
- Use the **northbound** API for operations (status, event stream, maintenance mode, release) and diagnose **southbound**
  failures (TCP, authentication) from the controller's events.
- Troubleshoot a controller **fighting** another automation (an EEM applet) and resolve it without disabling the controller.
- Optional: see a fully centralised control plane with **OpenFlow** — Open vSwitch forwards nothing until flows are installed.

## 2. Scenario

The controller from Labs 17-05/17-06 is in production. It enforces a security baseline on every router: NTP, syslog and a
**Control Plane Policing (CoPP)** policy that protects the router CPU. Last month three incidents happened:

| Incident | What operations saw |
|---|---|
| INC-1 | The controller VM was rebooted during patching; the service desk asked if the network was down |
| INC-2 | A router showed "unreachable" in the controller for an hour, but users at that site had no complaints |
| INC-3 | The controller pushed the same syslog line to a router every few minutes for a whole night |

You reproduce each incident in the lab, explain it with evidence, and write the operating rules for the controller.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | HQ router (PC1 gateway) | Cisco IOSv 15.9 | 1 |
| R2 | Data-centre router | Cisco IOSv 15.9 | 1 |
| CTRL1 | Reconciler + northbound client; optional Mininet | Ubuntu 22.04/24.04, Python 3.10+, `PyYAML`, `netmiko`, `pytest`, `curl`, `iputils-ping`; optional `mininet`, `openvswitch-switch` | 1 |
| PC1 | HQ user | VPCS (or Alpine Linux) | 1 |
| MGMT-SW | Management LAN | Unmanaged switch | 1 |

> **Requirements and licensing:** IOSv is a CML reference platform image; CML-Free substitutes IOL-XE (same commands;
> CoPP and EEM are available in IOL-XE images, verify with `control-plane ?` on your image). All software on CTRL1 is free
> (`sudo apt install mininet openvswitch-switch` on Ubuntu for the optional Task 9, which needs root and runs inside the VM).
> Four licensed nodes plus an unmanaged switch fit the CML-Free 5-node limit.

## 4. Topology

```mermaid
flowchart TB
    CTRL1["CTRL1 Ubuntu 10.0.99.100<br/>reconciler.py · API :8080<br/>(optional Mininet s1)"] --- SW["MGMT-SW 10.0.99.0/24"]
    SW ---|"Gi0/0 10.0.99.31 SSH"| R1["R1 IOSv<br/>Lo0 10.0.0.1"]
    SW ---|"Gi0/0 10.0.99.32 SSH"| R2["R2 IOSv<br/>Lo0 10.0.0.2 · Lo20 10.0.20.1/24"]
    R1 ---|"Gi0/1 10.255.12.1/30 — Gi0/1 10.255.12.2/30<br/>OSPF area 0 (data path)"| R2
    R1 ---|"Gi0/2 10.0.10.1/24"| PC1["PC1 10.0.10.10"]
```

```mermaid
stateDiagram-v2
    [*] --> DRIFTED
    DRIFTED --> IN_SYNC: pushed + verified
    IN_SYNC --> IN_SYNC: no changes
    IN_SYNC --> QUARANTINED: 3rd remediation within 10 min
    DRIFTED --> UNREACHABLE: TCP/SSH failure
    IN_SYNC --> UNREACHABLE: TCP/SSH failure
    UNREACHABLE --> UNREACHABLE: retry after 30, 60, 120 ... 600 s
    UNREACHABLE --> IN_SYNC: reachable again
    DRIFTED --> AUTH_FAILED: login rejected
    AUTH_FAILED --> DRIFTED: operator release
    QUARANTINED --> DRIFTED: operator release
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.99.31/24 | Management / southbound SSH |
| R1 | GigabitEthernet0/1 | 10.255.12.1/30 | Link to R2, OSPF |
| R1 | GigabitEthernet0/2 | 10.0.10.1/24 | HQ LAN (passive OSPF) |
| R1 | Loopback0 | 10.0.0.1/32 | Router ID |
| R2 | GigabitEthernet0/0 | 10.0.99.32/24 | Management / southbound SSH |
| R2 | GigabitEthernet0/1 | 10.255.12.2/30 | Link to R1, OSPF |
| R2 | Loopback0 | 10.0.0.2/32 | Router ID |
| R2 | Loopback20 | 10.0.20.1/24 | Simulated server LAN |
| CTRL1 | ens3 | 10.0.99.100/24 | Reconciler, syslog receiver |
| PC1 | eth0 | 10.0.10.10/24, GW 10.0.10.1 | HQ user |
| Mininet h1 / h2 (optional) | h1-eth0 / h2-eth0 | 10.0.0.1/8, 10.0.0.2/8 | Mininet defaults, isolated inside CTRL1's network namespaces |

## 6. VLAN Table

Not applicable — routed links and an unmanaged management segment. The optional Mininet switch uses no VLANs.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg), [configs/initial/R2.cfg](configs/initial/R2.cfg) | Baseline: OSPF data path, SSH (start here) |
| [configs/final/R1.cfg](configs/final/R1.cfg), [configs/final/R2.cfg](configs/final/R2.cfg) | Baseline + desired state (CoPP, NTP, syslog) |
| [intent/desired.yaml](intent/desired.yaml) | Desired state the reconciler enforces |
| [scripts/recon_core.py](scripts/recon_core.py) | Offline logic: parsing, planning, state machine, backoff, quarantine |
| [scripts/reconciler.py](scripts/reconciler.py) | Reconcile loop, SSH/simulated southbound, northbound API |
| [tests/test_recon.py](tests/test_recon.py) | Offline tests, including a full failure cycle |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build, then start the reconciler.** Load the initial configs, `crypto key generate rsa modulus 2048`, save.
PC1: `ip 10.0.10.10/24 10.0.10.1`; check `ping 10.0.20.1`. On CTRL1, from the lab directory:

```bash
python3 -m venv .venv && . .venv/bin/activate && pip install PyYAML netmiko pytest
python3 -m pytest -q tests                                     # offline: 5 passed
export IOS_USER=netadmin; read -rs IOS_PASSWORD && export IOS_PASSWORD
export CONTROLLER_TOKEN="$(python3 -c 'import secrets; print(secrets.token_urlsafe(24))')"
python3 scripts/reconciler.py --bind 10.0.99.100 --interval 30 | tee reconciler.log
```

In a second terminal (same `CONTROLLER_TOKEN`):

```bash
API=http://10.0.99.100:8080/api/v1; AUTH="Authorization: Bearer $CONTROLLER_TOKEN"
curl -s -H "$AUTH" $API/status | python3 -m json.tool
curl -s -H "$AUTH" "$API/events?since=0" | python3 -m json.tool
```

The first cycle reports `remediated` for both routers. On R1 verify `show running-config | section control-plane|policy-map|class-map`
and `show policy-map control-plane`. Read `plan()` in `recon_core.py`: why are ACLs deleted and rebuilt instead of patched?

**Task 2 — Control plane vs data plane: CoPP under load.** CoPP applies a QoS policy to packets *punted to the route
processor* (control and management plane). Generate load from CTRL1 against R1 and, at the same time, transit traffic from PC1:

```text
R1# clear control-plane *
CTRL1$ sudo ping -f -s 1000 -c 3000 10.0.99.31        # to-the-router ICMP: class CM-COPP-ICMP, 32 kb/s
PC1>   ping 10.0.20.1 -c 100                           # through-the-router: CEF, not policed by CoPP
R1# show policy-map control-plane
R1# show ip ospf neighbor                              ! OSPF (class CM-COPP-ROUTING) stays FULL
```

Record: ping loss from CTRL1 (high), ping loss from PC1 (zero), `exceeded ... drop` counters in CM-COPP-ICMP, OSPF state.
The router protected its CPU and its routing protocol while the data plane forwarded transit traffic untouched. While the
flood runs, `ssh netadmin@10.0.99.31` still works — SSH from the management subnet is in CM-COPP-MGMT, which is not policed.

**Task 3 — INC-1: controller down, network up.** Start `PC1> ping 10.0.20.1 -c 300`, stop the reconciler (Ctrl+C), and
watch the pings continue. On R1, `show ip route ospf` and `show ip cef 10.0.20.0 255.255.255.0` are unchanged. Make a
change on R1 while the controller is down (`no ntp server 10.0.99.123`). Restart the reconciler: the first cycle detects
and repairs it (`remediated`, 1 command). Write the answer to the service desk for INC-1.

**Task 4 — INC-2: management plane down, data plane up.**

```text
R2(config)# interface GigabitEthernet0/0
R2(config-if)# shutdown
```

Follow `GET /events`: R2 becomes `UNREACHABLE` with `retry in 30 s`, then 60 s, 120 s (exponential backoff, capped at
600 s). Meanwhile `PC1> ping 10.0.20.1` keeps working and R1 `show ip ospf neighbor` stays FULL: the southbound path
(management plane) failed, not the forwarding path. Explain why the backoff matters for a controller managing thousands of
devices. `no shutdown` on R2 Gi0/0; within one backoff period R2 returns to `IN_SYNC`.

**Task 5 — Southbound authentication failure.** On R1 change the account the controller uses:

```text
R1(config)# username netadmin privilege 15 algorithm-type scrypt secret <a different lab password>
```

The next cycle reports `auth_failed` and R1 enters `AUTH_FAILED`; no further attempts are made (`next_attempt` is ignored).
Why is "stop retrying" the right behaviour here? (Hint: `login block-for` and account lockout policies on AAA servers.)
Restore the original password on R1, then release the hold through the northbound API:

```bash
curl -s -X POST -H "$AUTH" $API/devices/R1/release | python3 -m json.tool
```

**Task 6 — INC-3: the controller fights another automation.** Install a local EEM applet on R1 that removes the syslog
host every two minutes (it simulates a forgotten script or a second management tool):

```text
R1(config)# event manager applet FIGHT
R1(config-applet)# event timer watchdog time 120
R1(config-applet)# action 1.0 cli command "enable"
R1(config-applet)# action 2.0 cli command "configure terminal"
R1(config-applet)# action 3.0 cli command "no logging host 10.0.99.100"
R1(config-applet)# action 4.0 cli command "end"
```

Watch the events: `remediated` … `remediated` … then `QUARANTINED: drifting repeatedly`, after which the reconciler only
reports the drift (`not pushed (quarantined)`). Find the culprit on R1 with evidence:

```text
R1# show logging | include CONFIG_I
R1# show event manager policy registered
R1# show event manager history events
```

Fix the root cause (`no event manager applet FIGHT`), then `POST $API/devices/R1/release`; the next cycle remediates once
and stays `IN_SYNC`. Without quarantine, the two automations would rewrite the configuration forever and flood the logs.

**Task 7 — Planned work: maintenance mode through the northbound API.**

```bash
curl -s -X POST -H "$AUTH" -H 'Content-Type: application/json' -d '{"enabled": true}' $API/devices/R2/maintenance
# on R2: change something inside the managed scope, e.g. no ntp server 10.0.99.123 ; reconciler skips R2
curl -s -X POST -H "$AUTH" -H 'Content-Type: application/json' -d '{"enabled": false}' $API/devices/R2/maintenance
```

The next cycle restores R2. Explain the difference between maintenance (planned, operator-initiated) and quarantine
(automatic protection).

**Task 8 — Write the operating rules.** From Tasks 2–7 write five rules for running this controller in production (for
example: persist intent; alert on `AUTH_FAILED` immediately and never retry it automatically; page on `QUARANTINED`; use
maintenance mode for planned work; protect the control plane on every device; monitor forwarding separately from the
controller's own status).

**Task 9 (optional) — A centralised control plane with OpenFlow.** On CTRL1 (root required; Mininet creates hosts as
network namespaces inside the VM):

```text
$ sudo mn --topo single,2 --switch ovsk,protocols=OpenFlow13 --controller none
mininet> h1 ping -c 2 h2                                        ! fails: no controller, no flows
mininet> sh ovs-ofctl -O OpenFlow13 dump-flows s1               ! empty flow table
mininet> sh ovs-ofctl -O OpenFlow13 add-flow s1 in_port=1,actions=output:2
mininet> sh ovs-ofctl -O OpenFlow13 add-flow s1 in_port=2,actions=output:1
mininet> h1 ping -c 2 h2                                        ! works
mininet> sh ovs-ofctl -O OpenFlow13 dump-flows s1               ! n_packets counters increase
mininet> exit
$ sudo mn -c
```

Here *you* are the control plane: the switch has no forwarding logic of its own and only executes the flow table (data plane)
that the controller — `ovs-ofctl` acting as the southbound OpenFlow client — installs. Compare with R1/R2, which run their own
control plane (OSPF) and only receive configuration from the reconciler. If you install an OpenFlow controller (for example
an OpenFlow 1.3 learning-switch application), start Mininet with `--controller remote,ip=127.0.0.1,port=6653` instead.

## 9. Verification

| # | Check | Proves |
|---|---|---|
| 1 | `python3 -m pytest -q tests` → `5 passed` | Plan, state machine, backoff, quarantine and auth handling work offline |
| 2 | `GET /status` → both routers `IN_SYNC`; R1 `show policy-map control-plane` lists PM-COPP | Desired state enforced |
| 3 | Flood from CTRL1: CM-COPP-ICMP `exceeded` grows; PC1 transit pings 0 % loss; OSPF FULL | CoPP protects control plane, data plane unaffected |
| 4 | Reconciler stopped: PC1 pings continue; change made meanwhile repaired on restart | Controller is outside the data path (INC-1) |
| 5 | R2 Gi0/0 shut: R2 `UNREACHABLE` with growing retry interval; PC1 → 10.0.20.1 works | Management vs data plane (INC-2), backoff |
| 6 | Changed password: `AUTH_FAILED`, no retries; `release` after fix → `IN_SYNC` | Southbound auth failure handling |
| 7 | EEM applet: `QUARANTINED` after 3 fixes; culprit found in `show event manager policy registered` | Fight detection (INC-3) |
| 8 | Maintenance on: changes on R2 not repaired; off: repaired at next cycle | Northbound operational control |
| 9 | (Optional) Mininet: ping fails without flows, works after `add-flow`, `n_packets` grows | OpenFlow separates control (flows) from data (forwarding) |

## 10. Expected Output

Representative output; timestamps and counters differ.

```text
reconciler: southbound=ssh, interval=30s, API http://10.0.99.100:8080/api/v1
[   1] R1  remediated     IN_SYNC      27 command(s) pushed
[   2] R2  remediated     IN_SYNC      27 command(s) pushed
[   3] R2  unreachable    UNREACHABLE  TCP connection to device failed. ..., retry in 30 s
[   4] R2  unreachable    UNREACHABLE  TCP connection to device failed. ..., retry in 60 s
[   5] R2  unreachable    UNREACHABLE  TCP connection to device failed. ..., retry in 120 s
[   9] R1  auth_failed    AUTH_FAILED  Authentication to device failed. ...
[  10] R1  released       DRIFTED      operator cleared the hold
[  14] R1  remediated     IN_SYNC      1 command(s) pushed
[  15] R1  remediated     QUARANTINED  1 command(s) pushed - QUARANTINED: drifting repeatedly
[  16] R1  drift          QUARANTINED  1 command(s), not pushed (quarantined)
```

```text
R1# show policy-map control-plane
 Control Plane

  Service-policy input: PM-COPP

    Class-map: CM-COPP-ROUTING (match-all)
      412 packets, 35020 bytes
      5 minute offered rate 0000 bps
      Match: access-group name ACL-COPP-ROUTING

    Class-map: CM-COPP-MGMT (match-all)
      1206 packets, 98112 bytes
      Match: access-group name ACL-COPP-MGMT

    Class-map: CM-COPP-ICMP (match-all)
      3004 packets, 3094120 bytes
      5 minute offered rate 61000 bps, drop rate 30000 bps
      Match: access-group name ACL-COPP-ICMP
      police:
          cir 32000 bps, bc 1500 bytes
        conformed 1532 packets, 1577960 bytes; actions:
          transmit
        exceeded 1472 packets, 1516160 bytes; actions:
          drop
      ...
```

```text
R1# show logging | include CONFIG_I
*Dec 15 10:02:00.115: %SYS-5-CONFIG_I: Configured from console by  on vty1 (EEM:FIGHT)
*Dec 15 10:02:21.904: %SYS-5-CONFIG_I: Configured from console by netadmin on vty0 (10.0.99.100)
```

## 11. Troubleshooting Scenarios

**Fault A — The reconciler reports drift on every cycle for the policy-map**

- *Break it:* in `intent/desired.yaml` write the police line as `police cir 32000 conform-action transmit exceed-action drop`.
- *Symptoms:* R1 is remediated every cycle and ends in `QUARANTINED` although nobody touches the router.
- *Diagnose:* `GET /status` → `last_plan` always contains `policy-map PM-COPP`; compare with `show running-config | section policy-map`:
  IOS stores the line in its own canonical form (check what your release prints — if it differs from the intent text in
  more than spacing, the desired text never matches).
- *Fix:* write desired lines exactly as `show running-config` displays them (the reconciler only collapses spaces). The same
  root cause produces non-idempotent Ansible tasks.

**Fault B — SSH to the router is dropped during a flood**

- *Break it:* in `intent/desired.yaml` change the `ACL-COPP-MGMT` SSH entry to source `10.0.98.0 0.0.0.255` (wrong subnet)
  and restart the reconciler, which pushes the wrong ACL everywhere (a change on the router alone would be repaired within
  one cycle).
- *Symptoms:* during Task 2's flood, the reconciler's SSH sessions time out (`unreachable`), interactive SSH is slow.
- *Root cause:* SSH from 10.0.99.0/24 now falls into `class-default` (policed at 64 kb/s) together with other punted traffic.
- *Fix:* correct the ACL in the intent. Lesson: a wrong CoPP policy can cut the controller's own southbound path — test CoPP
  changes on one device and keep console access.

**Fault C — Unreachable, but ping works**

- *Break it:* on R2 `line vty 0 4` → `transport input telnet`.
- *Symptoms:* R2 `UNREACHABLE` with `TCP connection to device failed` or an SSH protocol error, but `ping 10.0.99.32` from
  CTRL1 succeeds.
- *Diagnose:* `nc -vz 10.0.99.32 22` fails; console: `show running-config | section line vty`, `show ip ssh`.
- *Fix:* `transport input ssh`. Reachability for a controller means "the southbound protocol works", not "ping works".

**Fault D — Route missing although the controller shows everything `IN_SYNC`**

- *Break it:* on R1 `interface GigabitEthernet0/1` → `ip ospf network broadcast` (R2 stays point-to-point).
- *Symptoms:* OSPF neighbor state flaps or the adjacency forms but routes are not installed; PC1 cannot reach 10.0.20.1;
  reconciler: `IN_SYNC` for both routers.
- *Root cause:* an OSPF network-type mismatch — a control-plane fault outside the controller's intent. The controller's status
  says nothing about forwarding.
- *Fix:* `no ip ospf network broadcast` (restore point-to-point). Monitor reachability separately from controller compliance.

## 12. Final Solution

- Both routers carry the desired state (CoPP, NTP, syslog) — [R1](configs/final/R1.cfg), [R2](configs/final/R2.cfg) — and
  `GET /status` shows `IN_SYNC`; the EEM applet is removed.
- Evidence for INC-1 (controller down, forwarding unaffected), INC-2 (management path down, forwarding unaffected) and
  INC-3 (fight with EEM, stopped by quarantine).
- Five operating rules (Task 8). Optional: Mininet flow-table evidence.

## 13. Lessons Learned

- A controller is a management/policy component; with distributed control planes (OSPF on each router) its failure stops
  changes, not packets. With a fully centralised control plane (OpenFlow) a controller failure *does* stop new flows — the
  architecture decides the blast radius.
- Management, control and data planes fail independently: an unreachable device can forward perfectly, and a compliant
  device can black-hole traffic. Monitor each one.
- CoPP is the router's own separation of planes: traffic *to* the CPU is classified and rate-limited, traffic *through* the
  router is forwarded by CEF.
- Closed-loop automation needs brakes: backoff for unreachable devices, no retries on authentication failure, quarantine on
  repeated drift, maintenance mode for planned work, and an event stream humans can read.

### References

- Cisco IOS Control Plane Policing: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/qos_plcshp/configuration/15-mt/qos-plcshp-15-mt-book/qos-plcshp-ctrl-pln-plc.html>
- Cisco IOS Embedded Event Manager: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/eem/configuration/15-mt/eem-15-mt-book.html>
- RFC 7426 — SDN Layers and Architecture Terminology: <https://www.rfc-editor.org/rfc/rfc7426>
- Open vSwitch `ovs-ofctl`: <https://www.openvswitch.org/support/dist-docs/ovs-ofctl.8.txt>
- Mininet walkthrough: <https://mininet.org/walkthrough/>

## 14. Cleanup and Reset

1. **Routers:** remove the EEM applet if still present (`no event manager applet FIGHT`), restore the original `netadmin`
   password, then `write erase` and `reload` and load `configs/initial`, or delete and rebuild the CML lab / GNS3 project.
2. **Reconciler:** Ctrl+C; delete `events.jsonl` and `reconciler.log`; `unset CONTROLLER_TOKEN IOS_USER IOS_PASSWORD`;
   `deactivate; rm -rf .venv`.
3. **Mininet (optional part):** `exit` the CLI and run `sudo mn -c` to remove namespaces, OVS bridges and leftover processes.
4. **PC1:** `clear ip` in VPCS.
