# Lab 18-03 — Multi-Device Provisioning over RESTCONF and NETCONF: Idempotent Intent, Drift Pruning and API Troubleshooting

**Scope:** Exam — ENCOR 350-401 v1.2 (4.6 configure and verify NETCONF and RESTCONF; 6.5 interpret RESTCONF response codes and payloads)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-18-03-multi-device-restconf-netconf-provisioning` |
| Track / Module | CCNP ENCOR — [18 NETCONF and RESTCONF](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | CML, EVE-NG, GNS3 (2 × Cat8000v + Ubuntu) |
| Requirements | Two Cat8000v 17.9+, Ubuntu with Python 3.10+ (ncclient, requests, PyYAML, pytest), unmanaged switch — see lab.yaml `requirements` |
| Exam mapping | ENCOR 350-401 v1.2 — 4.6, 6.5 |
| Validation status | Static review — configs checked by `tools/lint_configs.py`; `mdprov.py` passes `ruff`, `plan` and the offline `pytest` suite were executed; not run against a device |

## 1. Objective

- Express desired state for several devices in one YAML intent and validate it before touching the network.
- Configure IOS XE through RESTCONF (PUT = replace, PATCH = merge, DELETE on a list entry with two keys) and NETCONF (`edit-config` with `operation="replace"`/`"delete"` and `rollback-on-error`) using the same YANG models.
- Prove idempotency (re-running `apply` changes nothing) and remove drift (`--prune`).
- Verify by reading the configuration back over each API and by an end-to-end data-plane test.
- Troubleshoot NETCONF/RESTCONF failures from status codes, `ietf-restconf:errors` and `<rpc-error>` payloads.

## 2. Scenario

The network team manages a mixed estate: some sites' routers are reached over RESTCONF through a
web proxy, others over NETCONF. They want **one** source of truth for service loopbacks and static
routes, safe to run every night: it must not change a compliant device, must remove what someone
added by hand, and must report — not hide — every API error.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Managed over RESTCONF (HTTPS 443) | Cat8000v 17.9+ | 1 |
| R2 | Managed over NETCONF (SSH 830) | Cat8000v 17.9+ | 1 |
| AUTOMATION | Runs `mdprov.py` | Ubuntu 22.04/24.04, Python 3.10+ | 1 |
| MGMT-SW | Management LAN | Unmanaged switch | 1 |

## 4. Topology

```mermaid
flowchart LR
    AUTO["AUTOMATION 10.0.99.50<br/>mdprov.py + intent.yaml"] --- SW["MGMT-SW<br/>10.0.99.0/24"]
    SW -- "Gi1 10.0.99.11 · HTTPS 443" --- R1["R1 Cat8000v<br/>Lo0 10.0.0.1 · Lo10 10.10.10.1"]
    SW -- "Gi1 10.0.99.12 · SSH 830" --- R2["R2 Cat8000v<br/>Lo0 10.0.0.2 · Lo20 10.20.20.1"]
    R1 -- "Gi2 .1 — 10.255.12.0/30 — Gi2 .2" --- R2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi1 | 10.0.99.11/24 | Management, RESTCONF |
| R1 | Gi2 | 10.255.12.1/30 | WAN to R2 |
| R1 | Loopback0 / Loopback10 | 10.0.0.1/32 / 10.10.10.1/32 | Router ID / service loopback (provisioned) |
| R2 | Gi1 | 10.0.99.12/24 | Management, NETCONF |
| R2 | Gi2 | 10.255.12.2/30 | WAN to R1 |
| R2 | Loopback0 / Loopback20 | 10.0.0.2/32 / 10.20.20.1/32 | Router ID / service loopback (provisioned) |
| AUTOMATION | eth0 | 10.0.99.50/24 | Provisioning host |

Static routes (provisioned): R1 `10.20.20.1/32 via 10.255.12.2`; R2 `10.10.10.1/32 via 10.255.12.1`.
Unmanaged route on R2 at the start: `10.9.9.0/24 via 10.255.12.1` (to be pruned).

## 6. VLAN Table

Not applicable — the management LAN is a single unmanaged segment; all router links are routed.

## 7. Configuration Files

| Item | File |
|---|---|
| Initial configs | [R1](configs/initial/R1.cfg) · [R2](configs/initial/R2.cfg) (R2 contains the unmanaged route) |
| Final configs | [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) |
| Intent | [scripts/intent.yaml](scripts/intent.yaml) |
| Tool | [scripts/mdprov.py](scripts/mdprov.py) |
| Dependencies | [scripts/requirements.txt](scripts/requirements.txt) |
| Offline tests | [tests/test_mdprov.py](tests/test_mdprov.py) |

## 8. Implementation Steps

**Task 1 — Baseline.** Load `configs/initial/*.cfg` (replace `CHANGE_ME_LAB_ONLY`). On both
routers check `show platform software yang-management process` (all Running) and `show netconf-yang
status`. Confirm that `show ip route 10.20.20.1` on R1 has no route and that R2 has the extra
`10.9.9.0/24`.

**Task 2 — Client preparation.**

```bash
cd scripts && python3 -m venv .venv && . .venv/bin/activate && pip install -r requirements.txt
export LAB_NET_USER=netadmin; read -rs LAB_NET_PASSWORD && export LAB_NET_PASSWORD
mkdir -p certs    # save R1's HTTPS certificate as certs/R1.pem (see Lab 17-01)
ssh -p 830 netadmin@10.0.99.12 -s netconf    # check and accept R2's host key once, then Ctrl-C
```

**Task 3 — Read the code against the models.** Open `mdprov.py` and match each payload to the YANG
model: `rc_loopback` (PUT to `ietf-interfaces:interfaces/interface=<name>`), `rc_routes` (PATCH to
`Cisco-IOS-XE-native:native/ip/route`, list `ip-route-interface-forwarding-list` keyed by
`prefix` **and** `mask`), `rc_route_delete` (two keys separated by a comma in the URL), and
`nc_config` (`nc:operation="replace"` on the loopback, `nc:operation="delete"` on pruned routes).
Confirm the route list keys with `pyang -f tree` on `Cisco-IOS-XE-native.yang` (Module 19) or by
`GET .../native/ip/route` after adding one route by CLI.

**Task 4 — Plan.** `python3 mdprov.py intent.yaml plan` prints the exact requests. Change one prefix
in a copy of the intent to `10.20.20.5` with mask `255.255.255.0` and confirm `plan` refuses it
(`host bits set`, exit 2). Run `python3 -m pytest -q ../tests` (5 passed).

**Task 5 — Apply and verify.**

```bash
python3 mdprov.py intent.yaml --ca-dir certs apply
python3 mdprov.py intent.yaml --ca-dir certs verify
```

R1 must show `PUT ... -> 201` (first run) and `PATCH ... -> 204`; R2 `edit-config running -> ok`.
`verify` reports R1 *in sync* and R2 `extra route 10.9.9.0/255.255.255.0` (exit 1).

**Task 6 — Idempotency and pruning.** Run `apply` again: PUT now returns 204 and nothing changes on
the routers (`show archive config differences` or compare `show running-config | include
Loopback|ip route` before and after). Then `apply --prune`: R2 receives `operation="delete"` for
10.9.9.0/24. Run `verify` — both devices *in sync*, exit 0.

**Task 7 — Data-plane proof.** `ping 10.20.20.1 source Loopback10` on R1 succeeds; `traceroute
10.10.10.1 source Loopback20` on R2 shows one hop. On R2: `show netconf-yang statistics` (in-rpcs
increased, no rpc-errors); on R1: `show running-config interface Loopback10`.

**Task 8 — Troubleshooting tickets.** Introduce each fault from section 11, run `apply`, read the
error the tool prints, fix the device, re-run. For each, record: HTTP status or `error-tag`, which
device component produced it, and the fix.

## 9. Verification

| Command | What it proves |
|---|---|
| `mdprov.py ... plan` and `pytest` | Payloads match the models; intent validated before use |
| `mdprov.py ... apply` output | RESTCONF 201/204 and NETCONF `<ok/>` |
| `mdprov.py ... verify` → exit 0 | Read-back over both APIs matches the intent, no extra routes |
| Second `apply` → PUT 204, no config change | Idempotent |
| `show ip route static` (R1, R2) | Exactly the intended static route on each router |
| `ping 10.20.20.1 source Loopback10` (R1) | The provisioned state works end to end |
| `show netconf-yang sessions`, `show netconf-yang statistics` (R2) | Sessions and RPCs from AUTOMATION, no rpc-errors |

## 10. Expected Output

Representative output of the `--prune` run in Task 6 (Loopback10 already exists, so PUT returns 204; status codes per RFC 8040):

```text
$ python3 mdprov.py intent.yaml --ca-dir certs apply --prune
== R1 (restconf 10.0.99.11)
  R1: GET ietf-interfaces:interfaces -> 200
  R1: GET Cisco-IOS-XE-native:native/ip/route -> 200
  R1: PUT ietf-interfaces:interfaces/interface=Loopback10 -> 204
  R1: PATCH Cisco-IOS-XE-native:native/ip/route -> 204
  R1: GET ietf-interfaces:interfaces -> 200
  R1: GET Cisco-IOS-XE-native:native/ip/route -> 200
  in sync with intent
== R2 (netconf 10.0.99.12)
  R2: edit-config running -> ok
  in sync with intent
```

```text
R1# show ip route static
      10.0.0.0/8 is variably subnetted, 7 subnets, 2 masks
S        10.20.20.1/32 [1/0] via 10.255.12.2
```

```text
$ python3 mdprov.py intent.yaml --ca-dir certs apply
== R1 (restconf 10.0.99.11)
  R1: PUT ietf-interfaces:interfaces/interface=Loopback10 -> 401
  ERROR R1 PUT ietf-interfaces:interfaces/interface=Loopback10: HTTP 401 ...
```

## 11. Troubleshooting Scenarios

**Fault A — RESTCONF 401 Unauthorized**

- *Break it:* on R1 `no ip http authentication local`.
- *Symptoms:* every request to R1 fails with HTTP 401; R2 still works.
- *Diagnose:* `show running-config | include ip http`; `curl -u netadmin` gives the same result, so it is not the script.
- *Fix:* `ip http authentication local`.

**Fault B — NETCONF rejects the session or every RPC (privilege)**

- *Break it:* on R2 `username netadmin privilege 1 ...` and `no aaa authorization exec default local`.
- *Symptoms:* the SSH connection to 830 closes or edit-config returns `access-denied`.
- *Diagnose:* `show netconf-yang sessions` (no session), `show logging | include DMI|NETCONF`.
- *Fix:* privilege-15 user or exec authorisation granting level 15.

**Fault C — `edit-config` to running is refused**

- *Break it:* on R2 `netconf-yang feature candidate-datastore`.
- *Symptoms:* the tool prints `R2 rpc-error ...` (running is no longer writable; the server advertises `:candidate` instead of `:writable-running`).
- *Diagnose:* `show netconf-yang status` (candidate enabled); the capability list (`nc_capabilities.py` from Lab 18-01).
- *Fix:* either remove the feature, or change the tool to the candidate workflow (lock, edit candidate, validate, commit — Lab 18-01). Discuss which is better for a nightly job.

**Fault D — RESTCONF 404/400 on prune**

- *Break it:* in `rc_route_delete` join the keys with `/` instead of `,`.
- *Symptoms:* `DELETE .../ip-route-interface-forwarding-list=10.9.9.0/255.255.255.0 -> 404` (or 400), with an `ietf-restconf:errors` body; the extra route stays.
- *Fix:* multiple list keys are comma-separated in the order the model defines them (RFC 8040 §3.5.3). `pytest` test `test_route_delete_url_uses_both_keys` catches the regression.

**Fault E — RESTCONF 409 when re-running**

- *Break it:* change `rc_loopback` to use POST to `ietf-interfaces:interfaces`.
- *Symptoms:* first run 201, second run 409 `data-exists` — the job is no longer idempotent.
- *Fix:* use PUT on the list entry for desired-state tools; POST is for "create only".

## 12. Final Solution

One intent file drives both routers: R1 through RESTCONF (PUT/PATCH/DELETE), R2 through NETCONF
(edit-config with replace/delete and rollback-on-error). Re-running changes nothing, `--prune`
removed the unmanaged 10.9.9.0/24 route, `verify` reads both devices back and exits 0, and the
loopbacks reach each other. Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg).

## 13. Lessons Learned

- RESTCONF and NETCONF are two encodings of the same models; one tool can drive both.
- PUT and `operation="replace"` give idempotent desired state; POST and `create` do not.
- Lists with several keys need every key, comma-separated in RESTCONF URLs.
- Always read back over the API and test the data plane — a 204 only means the device accepted the change.
- The status code and the error payload (`error-tag`, `error-path`) are the first diagnostic, before any debug.

## 14. Cleanup and Reset

1. Re-apply `configs/initial/R1.cfg` and `configs/initial/R2.cfg` (or on R1 `no interface Loopback10`, `no ip route 10.20.20.1 255.255.255.255 10.255.12.2`; on R2 `no interface Loopback20`, `no ip route 10.10.10.1 255.255.255.255 10.255.12.1`, `ip route 10.9.9.0 255.255.255.0 10.255.12.1`).
2. Undo any fault: `ip http authentication local`, privilege 15 for `netadmin`, `no netconf-yang feature candidate-datastore`.
3. AUTOMATION: `unset LAB_NET_PASSWORD`, delete `scripts/certs/`, `.venv`, `__pycache__` and `.pytest_cache`; `ssh-keygen -R "[10.0.99.12]:830"` if R2 is rebuilt.
4. GNS3: stop the nodes and delete the project, or rebuild with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/18-netconf-and-restconf/labs/encor-lab-18-03-multi-device-restconf-netconf-provisioning --replace`. CML: Stop → Wipe → Delete.
