# Lab 17-03 — Intent-Based Configuration Pipeline with Verification and Rollback

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-17-03-config-pipeline-rollback` |
| Track / Module | CCNA — [17 Automation and Programmability](../../README.md) |
| Level | 3 Advanced — production-style automation: idempotency, verification, failure handling |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | CML, EVE-NG, GNS3 (Catalyst 8000V + Ubuntu VM) |
| Requirements | Catalyst 8000V 17.9+ with RESTCONF, Ubuntu VM with Python 3.10+ (free); 3 nodes — CML-Free only with an IOS XE image, see section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 6.2, 6.5, 6.6, 6.7; prepares for v2.0 hands-on automation |
| Validation status | Static review — Python checked with `ruff`, unit tests run offline, pipeline logic exercised against a mock; not executed against a device |

## 1. Objective

- Treat a version-controlled **intent file** (YAML) as the single source of truth for a defined scope of the device.
- Build a pipeline with clear stages and exit codes: **validate → backup → plan → apply → verify → idempotency check**.
- Use RESTCONF **PUT** for idempotent, declarative changes and explain why it is safer than POST/PATCH for this purpose.
- Detect **drift** (someone changed the device by hand) with a read-only plan.
- Handle failure: roll back automatically when the device rejects part of a change, and restore manually from a backup.
- Keep the engineering hygiene of production code: offline unit tests, linting, no secrets in files, TLS verification, timeouts.

## 2. Scenario

After Lab 17-01 (single API calls) the team wants to make *all* interface changes on WAN routers through code review and a
pipeline. Requirements from the change board:

| # | Requirement |
|---|---|
| C1 | Every change starts as a pull request to `intent/<device>.yaml`; the pipeline must reject invalid intent before touching a device |
| C2 | A backup is taken before every run; every run prints a plan |
| C3 | A second run with the same intent must report **no changes** (idempotency) |
| C4 | If any step fails after the first change, the device returns to its previous state automatically |
| C5 | Operations can check at any time whether the device still matches the intent (drift) |
| C6 | The management interface is out of scope and must never be modified by automation |

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Managed IOS XE router | Catalyst 8000V 17.9+ (4 GB RAM, 2 vCPU) | 1 |
| AUTO1 | Pipeline runner | Ubuntu 22.04/24.04 VM, Python 3.10+, `PyYAML`, `requests`, `ruff` | 1 |
| PC1 | LAN host (optional, for end-to-end tests) | VPCS or Alpine Linux | 1 |

> **Requirements and licensing:** Catalyst 8000V is a Cisco CML reference platform image (CML Personal/Enterprise) and can be
> downloaded with a Cisco account for GNS3/EVE-NG. The topology has 3 nodes, but `tools/cml_lab.py --profile free`
> substitutes IOL-XE, which does **not** provide RESTCONF — on CML-Free import the IOS XE image yourself or point the pipeline
> at a free Cisco DevNet always-on IOS XE sandbox (adapt `RESTCONF_HOST` and the intent to interfaces that sandbox allows).
> Python and all libraries are free. Packet Tracer is not suitable.

## 4. Topology

```mermaid
flowchart LR
    GIT["intent/R1.yaml<br/>(reviewed change)"] --> AUTO1
    AUTO1["AUTO1 Ubuntu<br/>10.0.99.100<br/>pipeline.py"] -- "HTTPS 443 RESTCONF<br/>10.0.99.0/24" --- R1["R1 Cat8000V<br/>Gi1 10.0.99.1 (out of scope)<br/>Gi2 10.0.10.1 · Lo100 · Lo101"]
    R1 -- "GigabitEthernet2 10.0.10.0/24" --- PC1["PC1<br/>10.0.10.10"]
    AUTO1 --> BK["backups/R1-&lt;UTC time&gt;.json"]
```

```mermaid
flowchart LR
    V["validate<br/>(offline)"] -->|ok| B["backup<br/>GET interfaces"] --> P["plan<br/>GET + diff"]
    P -->|no changes| D0["exit 0"]
    P -->|changes| A["apply<br/>PUT per interface"] --> VE["verify<br/>GET + oper-status"]
    VE -->|ok| I["idempotency check<br/>plan again"] -->|empty| D1["exit 0"]
    I -->|not empty| D5["exit 5"]
    A -->|HTTP error| R["rollback<br/>PUT saved / DELETE created"]
    VE -->|mismatch| R
    R -->|ok| D4["exit 4"]
    R -->|failed| D6["exit 6 - manual action"]
    V -->|invalid| D3["exit 3"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Managed by | Description |
|---|---|---|---|---|
| R1 | GigabitEthernet1 | 10.0.99.1/24 | CLI only (C6) | Management, RESTCONF |
| R1 | GigabitEthernet2 | 10.0.10.1/24 | Pipeline | LAN |
| R1 | Loopback100 | 10.0.0.100/32 | Pipeline | Monitoring anchor |
| R1 | Loopback101 | 10.0.0.101/32 | Pipeline | Future BGP router ID |
| R1 | Loopback102 | 10.0.99.50/32 (rejected) | Pipeline (bad change) | Used in the failure exercise |
| AUTO1 | ens3 | 10.0.99.100/24 | — | Pipeline runner |
| PC1 | eth0 | 10.0.10.10/24, GW 10.0.10.1 | — | LAN host |

## 6. VLAN Table

Not applicable — routed interfaces only; no switching in this lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/initial/R1.cfg](configs/initial/R1.cfg) | Baseline before the pipeline (start here) |
| [configs/final/R1.cfg](configs/final/R1.cfg) | Device state after a successful run of `intent/R1.yaml` |
| [intent/R1.yaml](intent/R1.yaml) | Desired state (source of truth) |
| [intent/R1-change-bad.yaml](intent/R1-change-bad.yaml) | Change request that the router rejects → automatic rollback |
| [intent/R1-invalid.yaml](intent/R1-invalid.yaml) | Intent that fails offline validation |
| [scripts/intent.py](scripts/intent.py) | Offline logic: load, validate, render JSON body, normalise, diff |
| [scripts/rc_client.py](scripts/rc_client.py) | RESTCONF client: env-var credentials, TLS verification, timeouts |
| [scripts/pipeline.py](scripts/pipeline.py) | Pipeline: `validate`, `plan`, `apply`, `rollback` |
| [tests/test_intent.py](tests/test_intent.py) | Offline unit tests |
| [scripts/requirements.txt](scripts/requirements.txt) | Python dependencies |

Build R1 from the **initial** config: `python3 tools/gns3_lab.py build <lab-dir> --server <url> --start --push-configs --configs initial`.
Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Prepare AUTO1 and the pre-merge checks.** From the lab directory:

```bash
python3 -m venv .venv && . .venv/bin/activate
pip install -r scripts/requirements.txt ruff
ruff check scripts tests                              # lint (the repository's ruff.toml rules)
python3 -m unittest discover -s tests -v              # offline unit tests of the diff/validation logic
python3 scripts/pipeline.py validate --intent intent/R1.yaml
python3 scripts/pipeline.py validate --intent intent/R1-invalid.yaml; echo "exit=$?"   # exit=3
```

These three steps are what a CI system would run on every pull request (C1) — they need no device and no credentials.

**Task 2 — Credentials and TLS.** Never put credentials in the intent or the code:

```bash
export RESTCONF_HOST=10.0.99.1 RESTCONF_USER=netadmin RESTCONF_TIMEOUT=10
read -rs RESTCONF_PASSWORD && export RESTCONF_PASSWORD
# Preferred: trust the router's self-signed certificate explicitly
#   R1# show crypto pki certificates verbose  -> export the self-signed trustpoint certificate to router.pem
export RESTCONF_VERIFY=$PWD/router.pem          # lab shortcut: RESTCONF_VERIFY=false
```

**Task 3 — Plan (read-only).** `python3 scripts/pipeline.py plan --intent intent/R1.yaml; echo "exit=$?"`.
Expect `UPDATE GigabitEthernet2` (description) and `CREATE Loopback100/101`, exit code **2** = "changes pending". Read
`intent.py:diff()` — it compares only the leaves the pipeline manages (description, enabled, IPv4), so unrelated
operational fields never cause false differences.

**Task 4 — Apply.** `python3 scripts/pipeline.py apply --intent intent/R1.yaml`. Follow the stages in the output:
a backup file appears in `backups/`; each change is a `PUT` to
`/restconf/data/ietf-interfaces:interfaces/interface=<name>`; `verify` re-reads every interface and checks loopback
oper-status; the idempotency check plans again and must be empty. On R1 confirm with `show running-config | section Loopback10`
and `show archive log config all` (the RESTCONF changes are logged like CLI changes).

**Task 5 — Prove idempotency (C3).** Run `apply` again: the plan is empty, nothing is sent, exit code 0. **Why PUT:** PUT
replaces the target resource with exactly the body sent, so repeating it yields the same state (idempotent by definition in
RFC 9110). POST creates and fails with 409 if the resource exists; PATCH merges and cannot remove leaves that disappeared from
the intent.

**Task 6 — Drift detection (C5).** On R1 change something by hand:

```text
R1(config)# interface Loopback100
R1(config-if)# description changed by hand
```

`python3 scripts/pipeline.py plan --intent intent/R1.yaml` now exits with **2** and shows the drift. Decide: either update the
intent through review, or run `apply` to restore the reviewed state. Scheduling `plan` (e.g. every hour) turns this into
drift monitoring.

**Task 7 — Failure and automatic rollback (C4).** Apply the change request:

```bash
python3 scripts/pipeline.py apply --intent intent/R1-change-bad.yaml; echo "exit=$?"
```

Local validation passes (the intent itself is consistent), the first PUT (Loopback101 description) succeeds, the PUT for
Loopback102 is rejected because 10.0.99.50/32 overlaps the management subnet on GigabitEthernet1 (the exact HTTP status and
`error-message` text vary by release; a 400 with an "overlaps" or "inconsistent value" message is typical). The pipeline
rolls back in reverse order: Loopback102 is skipped or deleted, Loopback101 gets its previous description back. Exit code 4.
Verify with `plan --intent intent/R1.yaml` → exit 0 (device equals the last good intent).

**Task 8 — Manual rollback from a backup.** Restore the pre-lab state of the managed interfaces:

```bash
ls backups/
python3 scripts/pipeline.py rollback --intent intent/R1.yaml --backup backups/R1-<first-run>.json
```

Interfaces that did not exist in the backup are deleted; changed ones are restored with PUT. Then `apply` again to return to the intent.

**Task 9 — Device-side safety net and alternatives (discussion).** The pipeline's rollback is application-level. IOS XE
also offers a device-side rollback: take `archive config` before a run and `configure replace bootflash:archive/R1-<n>` if the
pipeline cannot recover (exit 6). Some IOS XE releases expose checkpoint/rollback RPCs over RESTCONF/NETCONF (Cisco-IA model);
check the programmability guide for your release before relying on them. The same workflow in Ansible is
`cisco.ios.ios_interfaces`/`ios_l3_interfaces` with `state: replaced`, run with `--check --diff` as the plan stage.

**Task 10 — Shift left (exercise).** Loopback102's overlap was caught only by the device. Extend the `plan` stage to fetch all
interfaces (`rc.get_all_interfaces()`) and reject intent that overlaps any address on an unmanaged interface — then rerun Task 7:
the pipeline should now stop with exit code 3 before any change. Add a unit test for the new check.

## 9. Verification

| # | Check | Expected |
|---|---|---|
| 1 | `ruff check scripts tests`; `python3 -m unittest discover -s tests` | `All checks passed!`; `OK` (4 tests) |
| 2 | `pipeline.py validate --intent intent/R1-invalid.yaml` | 4 problems, exit 3 |
| 3 | `pipeline.py plan` (fresh router) | 3 changes, exit 2 |
| 4 | `pipeline.py apply` | backup saved, 3 PUTs, verify ok, idempotency check empty, exit 0 |
| 5 | `pipeline.py apply` again | `No changes`, exit 0 |
| 6 | Manual description change, then `plan` | Drift shown, exit 2 |
| 7 | `apply --intent intent/R1-change-bad.yaml` | Error on Loopback102, rollback, exit 4; `plan` with R1.yaml afterwards exit 0 |
| 8 | R1 `show running-config interface GigabitEthernet1` | Unchanged in every run (C6) |
| 9 | `ls backups/` | One timestamped JSON file per `apply` |

## 10. Expected Output

Representative output of a first `apply`:

```text
=== validate (R1.yaml) ===
  3 interface(s), 0 problem(s)

=== backup ===
  saved .../backups/R1-20261209T101500Z.json

=== plan ===
  UPDATE  GigabitEthernet2
            description: 'LAN' -> 'LAN 10.0.10.0/24 - managed by pipeline'
  CREATE  Loopback100
            description: None -> 'Monitoring anchor - managed by pipeline'
            enabled: None -> True
            ipv4: None -> ['10.0.0.100/32']
  CREATE  Loopback101
            ...

=== apply ===
  PUT GigabitEthernet2: HTTP 204
  PUT Loopback100: HTTP 201
  PUT Loopback101: HTTP 201

=== verify ===
  all managed interfaces match the intent

=== idempotency check ===
  No changes: device already matches the intent.
```

Representative output of the bad change request:

```text
=== apply ===
  PUT Loopback101: HTTP 204
  ERROR PUT https://10.0.99.1/restconf/data/ietf-interfaces:interfaces/interface=Loopback102: HTTP 400 Bad Request: {"errors": ...}

=== rollback ===
  SKIP    Loopback102 (was never created)
  RESTORE Loopback101
exit=4
```

## 11. Troubleshooting Scenarios

**Fault A — Plan never empty (false drift)**

- *Break it:* in `intent.py:normalise()` compare the raw `ietf-ip:ipv4` dictionaries instead of the normalised address list.
- *Symptoms:* `apply` succeeds but the idempotency check reports changes every time; exit code 5.
- *Root cause:* the device returns data in a different but equivalent form (key order, extra leaves, list wrapping); comparing raw
  JSON is not a semantic comparison.
- *Fix:* normalise both sides to the managed leaves only (as the original code does). Lesson: idempotency depends on the diff.

**Fault B — HTTP 401/403 or TLS errors**

- *Symptoms:* `ERROR before any change was made: ... HTTP 401` or `SSLError: certificate verify failed`.
- *Diagnose:* the pipeline fails in `backup`, so nothing was changed. Check the environment variables, `ip http authentication local`,
  privilege 15 / `aaa authorization exec`, and the certificate file in `RESTCONF_VERIFY`.
- *Fix:* correct credentials or trust; never "fix" TLS by disabling verification outside the lab.

**Fault C — Timeout during apply**

- *Break it:* set `RESTCONF_TIMEOUT=0.001` (or block HTTPS from AUTO1 with the router's `MGMT-ONLY` ACL) after the plan stage.
- *Symptoms:* `ERROR ... Read timed out`, rollback starts; if the router is unreachable the rollback also fails → exit 6.
- *Root cause / lesson:* a timeout does not tell you whether the router applied the change. Exit 6 means a human must check the
  device (`plan` once it is reachable) and, if needed, use the device-side archive (`configure replace`).
- *Fix:* restore reachability, run `plan`, then `apply` or `rollback --backup`.

**Fault D — Intent touches the management interface**

- *Break it:* add `GigabitEthernet1` with a new address to the intent and run `apply`.
- *Symptoms:* the PUT succeeds, then every following request times out — the pipeline cut its own access; rollback fails (exit 6).
- *Fix:* console to R1 and restore Gi1 (`configure replace` from the archive). Prevention (C6): add an explicit deny list
  (e.g. reject `GigabitEthernet1` in `validate_intent`) — automation must protect its own management path.

## 12. Final Solution

- `intent/R1.yaml` applied: GigabitEthernet2 description, Loopback100 and Loopback101 — device state in
  [configs/final/R1.cfg](configs/final/R1.cfg).
- Pipeline guarantees: offline validation (exit 3), backup per run, plan with drift exit code (2), idempotent PUTs, verification,
  idempotency proof (exit 5 if violated), automatic rollback (exit 4) and explicit manual-action signal (exit 6).
- Exercise solution sketch (Task 10): in `make_plan()` collect every IPv4 network on interfaces **not** in the intent and return an
  error if any intent address overlaps one; call it before `apply` and exit 3.

Code: [pipeline.py](scripts/pipeline.py) · [intent.py](scripts/intent.py) · [rc_client.py](scripts/rc_client.py) ·
[tests](tests/test_intent.py).

## 13. Lessons Learned

- Declarative intent + diff + idempotent writes = predictable automation; a plan you can read before anything changes is
  the most valuable output of a pipeline.
- Validate as early as possible (offline, in CI) — but the device remains the final validator, so design for partial failure.
- Rollback must be scoped (only what the run touched), ordered (reverse) and verified; "rollback failed" must be loud.
- A timeout is an unknown outcome, not a failure; re-read state before deciding.
- Keep automation away from its own management path, keep secrets out of files, keep TLS verification on.
- Exit codes are the contract between your script and the scheduler or CI system that runs it.

### References

- RFC 8040 — RESTCONF Protocol (PUT/POST/PATCH semantics): <https://www.rfc-editor.org/rfc/rfc8040>
- RFC 8343 / RFC 8344 — YANG models for interfaces and IP: <https://www.rfc-editor.org/rfc/rfc8343>
- RFC 9110 — HTTP Semantics (idempotent methods): <https://www.rfc-editor.org/rfc/rfc9110>
- Cisco IOS XE Programmability Configuration Guide: <https://www.cisco.com/c/en/us/support/ios-nx-os-software/ios-xe-17/products-installation-and-configuration-guides-list.html>
- Ansible `cisco.ios.ios_interfaces` module: <https://docs.ansible.com/ansible/latest/collections/cisco/ios/ios_interfaces_module.html>

## 14. Cleanup and Reset

1. **Return R1 to the baseline:** `python3 scripts/pipeline.py rollback --intent intent/R1.yaml --backup backups/<first backup>.json`,
   or on the CLI `no interface Loopback100`, `no interface Loopback101`, `no interface Loopback102` (if present) and
   `interface GigabitEthernet2` → `description LAN`. Alternatively `configure replace` with the archive taken before the lab.
2. **Local files:** delete `backups/` (it contains device configuration data and must not be committed), `router.pem`, and the
   virtual environment (`deactivate; rm -rf .venv`). Restore any intent files you edited (`git checkout -- intent/`).
3. **Credentials:** `unset RESTCONF_HOST RESTCONF_USER RESTCONF_PASSWORD RESTCONF_VERIFY RESTCONF_TIMEOUT`.
4. **Full reset:** on R1 `write erase` and `reload`, then push `configs/initial` again; or stop, wipe and delete the CML lab /
   delete the GNS3 project (GUI or the **Delete** button of `python3 tools/gns3_launcher.py`).
5. **DevNet sandbox:** if you used one, delete the objects you created and release the reservation.
