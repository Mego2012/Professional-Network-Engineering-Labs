# Lab 17-01 — REST APIs with Python requests: RESTCONF CRUD and JSON Parsing

| Item | Value |
|---|---|
| Lab ID | `encor-lab-17-01-restconf-requests-json` |
| Track / Module | CCNP ENCOR — [17 REST APIs](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | CML, EVE-NG, GNS3 (Cat8000v + Ubuntu); optional Cisco DevNet Catalyst Center sandbox |
| Requirements | Catalyst 8000V 17.9+ (CML reference image, own licence or free DevNet sandbox), Ubuntu with Python requests; optional free DevNet Catalyst Center sandbox |
| Exam mapping | ENCOR 350-401 v1.2 — Automation: REST response codes and payloads, controller APIs; Security: REST API security |
| Validation status | Static review — scripts pass `ruff`; offline (`--from-file`) and `--dry-run` modes executed; not run against a device |

## 1. Objective

- Enable RESTCONF on IOS-XE securely (HTTPS only, local authentication, source ACL).
- Trust a self-signed device certificate properly instead of disabling TLS verification.
- Read YANG-modelled JSON with Python `requests`, navigate nested dictionaries/lists and join configuration with operational state.
- Perform create (PUT), update (PATCH), read (GET) and delete (DELETE) and interpret 200/201/204/400/401/404/409/415 responses and RESTCONF error payloads.
- Use token authentication and pagination against a controller API (Catalyst Center sandbox, optional).

## 2. Scenario

The NOC dashboard team wants interface data from routers as JSON instead of screen-scraped
CLI, and the provisioning team wants to create service loopbacks through an API with clear
success/failure reporting. You enable RESTCONF on a Cat8000v, write and test the client
scripts, and finish with the same patterns against a Catalyst Center sandbox.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | RESTCONF server | Cat8000v 17.9+ (CSR1000v 17.3 works) — IOSv does **not** support RESTCONF | 1 |
| AUTOMATION | API client | Ubuntu 22.04/24.04, Python 3.10+, `curl`, `openssl` | 1 |
| SANDBOX | Catalyst Center | Cisco DevNet sandbox reservation (optional; needs Internet access) | 0–1 |

## 4. Topology

```mermaid
flowchart LR
    AUTO["AUTOMATION<br/>10.0.99.50<br/>Python requests"] -- "eth0 — 10.0.99.0/24 — Gi1<br/>HTTPS 443 (RESTCONF)" --- R1["R1 Cat8000v<br/>Gi1 10.0.99.11<br/>Lo0 10.0.0.1, Lo100 10.100.100.1"]
    AUTO -. "eth1 — NAT/Internet (optional)<br/>HTTPS (Intent API)" .- SB["DevNet Catalyst Center<br/>sandbox"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi1 | 10.0.99.11/24 | Management + RESTCONF |
| R1 | Loopback0 | 10.0.0.1/32 | Router ID (pre-configured) |
| R1 | Loopback100 | 10.100.100.1/32 | Created by the API in Task 5 |
| AUTOMATION | eth0 | 10.0.99.50/24 | API client |
| AUTOMATION | eth1 | DHCP/NAT | Optional Internet for the sandbox |

## 6. VLAN Table

Not applicable — a single point-to-point management segment.

## 7. Configuration Files

| Item | File |
|---|---|
| Device final config | [configs/final/R1.cfg](configs/final/R1.cfg) |
| Dependencies | [scripts/requirements.txt](scripts/requirements.txt) |
| Shared HTTP/TLS/credential helpers | [scripts/api_common.py](scripts/api_common.py) |
| Read + parse interfaces | [scripts/restconf_interfaces.py](scripts/restconf_interfaces.py) |
| Loopback CRUD | [scripts/restconf_loopback.py](scripts/restconf_loopback.py) |
| Catalyst Center inventory (optional) | [scripts/catalyst_center_inventory.py](scripts/catalyst_center_inventory.py) |
| Payload examples | [loopback100_put.json](scripts/payloads/loopback100_put.json) · [sample_interfaces_response.json](scripts/payloads/sample_interfaces_response.json) · [sample_restconf_error.json](scripts/payloads/sample_restconf_error.json) |

## 8. Implementation Steps

**Task 1 — Enable RESTCONF.** Apply [R1.cfg](configs/final/R1.cfg) without Loopback100.
The key lines are `ip http secure-server`, `ip http authentication local`, `no ip http
server`, `ip http access-class ipv4 API-CLIENTS` and `restconf`. Wait about a minute, then
`show platform software yang-management process` must show the processes running.

**Task 2 — Trust the device certificate (do not disable verification).** IOS-XE creates a
self-signed trustpoint for the HTTPS server. Export it from the client and verify the
fingerprint against the device:

```bash
openssl s_client -connect 10.0.99.11:443 -showcerts </dev/null 2>/dev/null \
  | openssl x509 -outform PEM > r1.pem
openssl x509 -in r1.pem -noout -fingerprint -sha256 -subject
```

On R1, `show crypto pki certificates verbose TP-self-signed-<n>` shows the same SHA-256
fingerprint. Because the certificate's subject usually does not contain the IP address,
hostname verification may still fail; the clean fix is a certificate with a SAN for
10.0.99.11 (enrol from a lab CA, or `crypto pki trustpoint` with `subject-alt-name`).
`--insecure` exists only as a last resort and prints a warning on every run.

**Task 3 — Client environment.**

```bash
cd scripts && python3 -m venv .venv && . .venv/bin/activate && pip install -r requirements.txt
export LAB_API_USER=netadmin
read -rs LAB_API_PASSWORD && export LAB_API_PASSWORD
export LAB_CA_BUNDLE="$PWD/r1.pem"
```

**Task 4 — Read and parse.**

```bash
python3 restconf_interfaces.py --from-file payloads/sample_interfaces_response.json   # offline first
python3 restconf_interfaces.py --host 10.0.99.11 -v
python3 restconf_interfaces.py --host 10.0.99.11 --json
```

Study `summarize()`: the config response is `{"ietf-interfaces:interfaces": {"interface":
[...]}}` — a dict containing a list of dicts. IPv4 addresses are nested under the augmenting
module key `ietf-ip:ipv4`. Counters come from `interfaces-state` and are joined by name.

**Task 5 — CRUD a loopback.**

```bash
python3 restconf_loopback.py --host 10.0.99.11 create --number 100 --ip 10.100.100.1 \
        --description "Created by RESTCONF" --dry-run        # inspect method, URL, body
python3 restconf_loopback.py --host 10.0.99.11 create --number 100 --ip 10.100.100.1 \
        --description "Created by RESTCONF"                  # 201 created
python3 restconf_loopback.py --host 10.0.99.11 create --number 100 --ip 10.100.100.1   # 204 (PUT replaced)
python3 restconf_loopback.py --host 10.0.99.11 update --number 100 --description "Updated by RESTCONF PATCH"  # 204
python3 restconf_loopback.py --host 10.0.99.11 show --number 100      # 200 + JSON
```

Compare `show running-config interface Loopback100` after each step. Then delete it
(`delete --number 100` → 204), delete again (404 — the script treats this as success
because the desired end state is reached), and recreate it with the PATCH description to
match the final configuration.

**Task 6 — Provoke and read errors.**

| Try | Expected |
|---|---|
| Wrong password in `LAB_API_PASSWORD` | 401 unauthorized |
| `curl` with `-H "Content-Type: application/json"` on a PATCH | 415 unsupported media type |
| `create --number 100 --ip 10.100.100.300` | rejected locally by `ipaddress` before any request |
| `curl -X POST` of `payloads/loopback100_put.json` to `/restconf/data/ietf-interfaces:interfaces` when Loopback100 exists | 409 with `error-tag` `data-exists` (compare with [sample_restconf_error.json](scripts/payloads/sample_restconf_error.json)) |
| `show --number 999` | 404 not found |

**Task 7 (optional) — Catalyst Center sandbox.** Reserve or open the DevNet Catalyst
Center sandbox, then:

```bash
export CC_URL="https://<sandbox-host-from-your-reservation>"
export CC_USER="<sandbox-user>"
read -rs CC_PASSWORD && export CC_PASSWORD
python3 catalyst_center_inventory.py --dry-run
python3 catalyst_center_inventory.py --page-size 100 --csv devices.csv -v
```

The verbose output shows the token POST followed by paginated GETs.

## 9. Verification

| Check | What it proves |
|---|---|
| `show platform software yang-management process` | RESTCONF stack running |
| `restconf_interfaces.py -v` → `GET ... -> 200 OK` twice | Auth, TLS trust and Accept header correct |
| `restconf_loopback.py create` → `201 created` | PUT created the resource |
| `show running-config interface Loopback100` | Device state matches the API call |
| `restconf_loopback.py delete` → `204`, then `404` | DELETE semantics and idempotent end state |
| `show logging \| include RESTCONF\|DMI` | Changes made via the API are logged |
| `catalyst_center_inventory.py` prints `N device(s)` | Token auth + pagination work |

## 10. Expected Output

Representative output:

```text
$ python3 restconf_interfaces.py --host 10.0.99.11
Interface              Admin  Oper   IPv4                              In octets   Out octets  Description
GigabitEthernet1       up     up     10.0.99.11/255.255.255.0             1843322       992310  MGMT to AUTOMATION host
GigabitEthernet2       down   down   -                                          0            0  Unused
Loopback0              up     up     10.0.0.1/255.255.255.255                   0            0  Router ID
```

```text
$ python3 restconf_loopback.py --host 10.0.99.11 create --number 100 --ip 10.100.100.1 --description "Created by RESTCONF"
PUT Loopback100: 201 created

$ python3 restconf_loopback.py --host 10.0.99.11 update --number 100 --description "Updated by RESTCONF PATCH"
PATCH Loopback100: 204 success, no content

$ python3 restconf_loopback.py --host 10.0.99.11 show --number 999
GET Loopback999: 404 not found - check URI, module prefix and URL-encoded keys
  invalid-value: uri keypath not found
```

```text
R1# show running-config interface Loopback100
interface Loopback100
 description Updated by RESTCONF PATCH
 ip address 10.100.100.1 255.255.255.255
end
```

## 11. Troubleshooting Scenarios

**Fault A — RESTCONF returns 401 for a valid user**

- *Break it:* remove `ip http authentication local`.
- *Symptoms:* every call returns `401 unauthorized` although SSH login with the same account works.
- *Diagnose:* `show running-config | include ip http`; `curl -v -u netadmin ...` shows the 401 and `WWW-Authenticate`.
- *Root cause:* the HTTP server is not using the local database (it falls back to the enable password method).
- *Fix:* `ip http authentication local` (or an AAA method list with `ip http authentication aaa`).

**Fault B — Connection refused/timeout from the client**

- *Break it:* change API-CLIENTS to `permit 10.0.98.0 0.0.0.255`.
- *Symptoms:* `request failed: ... ConnectTimeout` or connection reset; the script exits 1 after the timeout instead of hanging.
- *Diagnose:* `show ip access-lists API-CLIENTS` (deny hits with `log`), `show ip http server status`.
- *Fix:* correct the ACL. Lesson: the timeout in `api_common.call` turns a silent hang into a clear error.

**Fault C — TLS verification failure**

- *Break it:* `unset LAB_CA_BUNDLE` and run without `--ca-bundle`.
- *Symptoms:* `TLS verification failed: ... CERTIFICATE_VERIFY_FAILED ... self-signed certificate`.
- *Root cause:* the device certificate is not issued by a CA the client trusts.
- *Fix:* pass the exported, fingerprint-verified certificate with `--ca-bundle r1.pem`, or install a CA-signed certificate on R1. Do not "fix" it by disabling verification.

**Fault D — 404 for an interface that exists**

- *Break it:* in a manual `curl`, request `.../interface=GigabitEthernet1/0/1` style names unencoded on a switch, or use `ietf-interface:interfaces` (typo in module name).
- *Symptoms:* 404 / `uri keypath not found`.
- *Root cause:* list keys containing `/` must be URL-encoded (`%2F`), and the module prefix must be exact.
- *Fix:* encode keys (`urllib.parse.quote(name, safe="")`, as `restconf_loopback.py` does) and copy module names from the YANG model (Module 19).

## 12. Final Solution

R1 serves RESTCONF over HTTPS only, authenticated against the local database and
restricted to 10.0.99.0/24 ([R1.cfg](configs/final/R1.cfg)); Loopback100 exists with the
description set by the PATCH. The scripts in [scripts/](scripts/requirements.txt) read and
join interface data, perform CRUD with status-code interpretation, and (optionally) list
Catalyst Center devices with token auth and pagination — all with timeouts, environment
credentials and verified TLS.

## 13. Lessons Learned

- Status codes are the API's answer — map each one to an action (fix request, re-auth, retry, give up).
- RESTCONF needs `application/yang-data+json`; module-qualified names appear in URIs and payloads.
- PUT replaces, PATCH merges, POST creates and fails with 409 if the resource exists.
- Always set timeouts; always verify TLS — trust a self-signed certificate explicitly instead of disabling verification.
- Controller APIs add tokens, pagination and asynchronous tasks on top of the same HTTP basics.

> **ملاحظة:** الرمز 204 يعني نجاحاً بدون محتوى في الرد، وهو الرد المعتاد لـ PATCH و DELETE في RESTCONF.

## 14. Cleanup and Reset

Make sure the lab objects are gone and the client forgets its credentials:

```bash
python3 scripts/restconf_loopback.py --host 10.0.99.11 delete --number 100   # 204, or 404 if already gone
unset LAB_API_USER LAB_API_PASSWORD LAB_CA_BUNDLE CC_URL CC_USER CC_PASSWORD
deactivate && rm -rf .venv
```

On R1 confirm with `show running-config interface Loopback100` (expect `Invalid input` / no output). Release the
DevNet sandbox reservation if you used one, and delete or reset the emulator project to repeat the lab.
