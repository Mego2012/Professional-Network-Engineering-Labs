# 09 — RESTCONF Client for IOS-XE

| Item | Value |
|---|---|
| Language / libraries | Python 3.10+, `requests` |
| Devices | Cisco IOS-XE 16.x/17.x (CSR1000v, Cat8000v, Catalyst 9000) with RESTCONF enabled |
| Offline demo | Yes — `--offline sample-input/interfaces.json` |
| Changes devices? | **Yes** for `create-loopback`, `delete-loopback`, `save` (use `--dry-run`) |
| Validation status | Static review + offline unit tests (HTTP mocked) |

## Purpose

RESTCONF (RFC 8040) exposes YANG-modelled configuration and state over HTTPS.
Instead of screen-scraping CLI, you `GET`/`PUT`/`DELETE` JSON documents whose
structure is defined by a model — here the standard `ietf-interfaces` (RFC 8343)
with the `ietf-ip` (RFC 8344) augmentation.

| Operation | HTTP | Resource |
|---|---|---|
| List interfaces | `GET` | `/restconf/data/ietf-interfaces:interfaces` |
| One interface | `GET` | `.../interface=GigabitEthernet1` (`/` in names is URL-encoded as `%2F`) |
| Create / update loopback | `PUT` (idempotent: 201 created, 204 replaced) | `.../interface=Loopback100` |
| Delete loopback | `DELETE` (404 if absent) | `.../interface=Loopback100` |
| Save configuration | `POST` | `/restconf/operations/cisco-ia:save-config` |

Media type for both `Accept` and `Content-Type`: `application/yang-data+json`.

## Requirements

- Python 3.10+, `pip install -r requirements.txt`.
- Device configuration (IOS-XE), shown with the lab placeholder:

```text
ip http secure-server
ip http authentication local
restconf
username restconf privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
```

Verify with `show platform software yang-management process` (`nginx` and
`confd` must be *Running*).

## Usage

Offline:

```bash
cd automation/09-restconf-client
python3 restconf_client.py --offline sample-input/interfaces.json list
python3 restconf_client.py --offline sample-input/interfaces.json --json get Loopback0
python3 restconf_client.py --offline sample-input/interfaces.json --dry-run \
    create-loopback 100 --ip 10.0.0.100 --description "RESTCONF demo"
```

Live:

```bash
export RESTCONF_USERNAME=restconf
read -rs RESTCONF_PASSWORD && export RESTCONF_PASSWORD
python3 restconf_client.py --host 10.0.99.1 --ca-bundle lab-ca.pem list
python3 restconf_client.py --host 10.0.99.1 --ca-bundle lab-ca.pem --dry-run create-loopback 100 --ip 10.0.0.100
python3 restconf_client.py --host 10.0.99.1 --ca-bundle lab-ca.pem create-loopback 100 --ip 10.0.0.100
python3 restconf_client.py --host 10.0.99.1 --ca-bundle lab-ca.pem delete-loopback 100
python3 restconf_client.py --host 10.0.99.1 --ca-bundle lab-ca.pem save
```

Equivalent `curl` for comparison: `curl -u restconf --cacert lab-ca.pem -H 'Accept: application/yang-data+json' https://10.0.99.1/restconf/data/ietf-interfaces:interfaces`.

Exit codes: `0` success, `1` HTTP or connection error (status and body are
logged), `2` usage error (e.g. invalid IP/mask).

## Sample Input

[`sample-input/interfaces.json`](sample-input/interfaces.json) — a representative
`GET` response for HQ-R1 in `ietf-interfaces` JSON encoding.

## Sample Output

[`sample-output/offline-session.txt`](sample-output/offline-session.txt) —
representative console output of `list`, a dry-run `create-loopback` (showing
the exact PUT body) and a `delete-loopback` that returns HTTP 404.

## Safe Execution

- **TLS is verified by default.** IOS-XE ships a self-signed certificate; the
  right fix is to enrol the device with your lab CA (`crypto pki trustpoint` +
  `ip http secure-trustpoint`) and pass `--ca-bundle`. `--insecure` exists for
  isolated labs only and logs a prominent warning because Basic-auth credentials
  could be intercepted.
- **Timeouts:** every request uses `(connect, read)` timeouts (default 5 s / 30 s).
- **Dry run:** `--dry-run` prints the method, URL and JSON body of every changing
  request and sends nothing (GETs still run so you can inspect state).
- **Scope limits:** the tool can only create/delete `LoopbackN`; it cannot touch
  physical interfaces, so a typo cannot shut your management port.
- **Running vs startup:** RESTCONF edits the running configuration. Run `save`
  only after verifying the change.
- Credentials come from environment variables or `getpass`; they are never logged.

## Design notes

- `PUT` replaces the whole interface resource — attributes not in the body are
  removed. Use `PATCH` (merge) when you only want to change one leaf.
- The HTTP layer is injected (`session` argument), which is what makes the
  offline mode and the unit tests possible without monkey-patching `requests`.

## Tests

```bash
python3 -m pytest -q automation/09-restconf-client
```
