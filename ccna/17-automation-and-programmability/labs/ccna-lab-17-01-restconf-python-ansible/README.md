# Lab 17-01 — RESTCONF with Python and Ansible on IOS-XE

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-17-01-restconf-python-ansible` |
| Track / Module | CCNA — [17 Automation and Programmability](../../README.md) |
| Level | 2 Intermediate — live device APIs: RESTCONF CRUD with Python and Ansible |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | CML, EVE-NG, GNS3 (Catalyst 8000V or CSR1000v + Ubuntu VM) |
| Requirements | Catalyst 8000V 17.x, Ubuntu VM with Python/Ansible (free), VPCS; 3 nodes, fits CML-Free node limit but needs an IOS XE image with RESTCONF — see section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 6.5, 6.6, 6.7; prepares for v2.0 hands-on Ansible |
| Validation status | Static review — router config checked by `tools/lint_configs.py`, Python checked with `ruff`, YAML with `yamllint`; not executed against a device |

## 1. Objective

- Enable RESTCONF (and NETCONF) securely on IOS-XE.
- Explore the YANG-modelled API with HTTP GET and interpret JSON responses.
- Create and delete an interface with HTTP PUT/DELETE from Python `requests`, with
  credentials from environment variables, TLS verification and request timeouts.
- Gather facts and push idempotent configuration with Ansible `cisco.ios` modules.
- Map the exercise to CRUD, HTTP verbs, status codes and JSON/YAML syntax.

## 2. Scenario

The network team wants to stop configuring branch routers by hand. As a pilot, they
want to prove on one IOS-XE router that (1) inventory data can be read programmatically,
(2) a standard object (a loopback for monitoring) can be created through an API in a
repeatable way, and (3) a management baseline can be enforced with Ansible so that every
re-run reports "no change" unless someone drifted from the standard.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | IOS-XE router with RESTCONF | Catalyst 8000V 17.9+ (preferred) or CSR1000v 17.3 | 1 |
| AUTO1 | Automation host | Ubuntu 22.04 VM, Python 3.10+, `requests`, `ansible-core`, `cisco.ios` collection | 1 |
| PC1 | LAN host (optional) | VPCS | 1 |

> Packet Tracer does not implement RESTCONF or Ansible connectivity; use CML, EVE-NG or GNS3.
> Cisco DevNet always-on IOS-XE sandboxes can also be used — adapt the host and credentials.

> **Requirements and licensing:** Catalyst 8000V (or CSR1000v) is a Cisco CML reference platform image and is downloadable with a Cisco account for GNS3/EVE-NG; it needs 4 GB RAM. The 3 nodes fit the CML-Free node limit, but tools/cml_lab.py --profile free substitutes IOL-XE, which does not provide the RESTCONF/HTTPS API used here - keep an IOS XE image or use a free Cisco DevNet always-on IOS XE sandbox. Ubuntu, Python, requests, ansible-core and the cisco.ios collection are free.

## 4. Topology

```mermaid
flowchart LR
    AUTO1["AUTO1 (Ubuntu)<br/>10.0.99.100<br/>Python requests, Ansible"] -- "HTTPS 443 (RESTCONF)<br/>SSH 22 (Ansible network_cli)<br/>10.0.99.0/24" --- R1["R1 Cat8000V<br/>GigabitEthernet1 10.0.99.1"]
    R1 -- "GigabitEthernet2 10.0.10.1/24" --- PC1["PC1<br/>10.0.10.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | GigabitEthernet1 | 10.0.99.1/24 | Management, RESTCONF/SSH |
| R1 | GigabitEthernet2 | 10.0.10.1/24 | LAN |
| R1 | Loopback100 | 10.0.0.100/32 | Created by the Python script (not in the base config) |
| AUTO1 | ens3 | 10.0.99.100/24 | Automation host |
| PC1 | eth0 | 10.0.10.10/24, GW 10.0.10.1 | LAN host |

## 6. VLAN Table

Not applicable — routed interfaces only; no switching in this lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | Router baseline: AAA, SSH, HTTPS, RESTCONF, NETCONF |
| [scripts/restconf_common.py](scripts/restconf_common.py) | Session, TLS and error helpers (env-var credentials) |
| [scripts/restconf_interfaces.py](scripts/restconf_interfaces.py) | GET hostname and interfaces (read-only) |
| [scripts/restconf_loopback.py](scripts/restconf_loopback.py) | PUT/DELETE a loopback (`--dry-run` available) |
| [scripts/requirements.txt](scripts/requirements.txt) | Python dependencies |
| [ansible/inventory.yml](ansible/inventory.yml) | Inventory (credentials via environment lookup) |
| [ansible/facts.yml](ansible/facts.yml) | `ios_facts` playbook (read-only) |
| [ansible/config.yml](ansible/config.yml) | `ios_config` / `ios_banner` baseline playbook |
| [ansible/requirements.yml](ansible/requirements.yml) | Ansible collections |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Router baseline.** Paste [R1.cfg](configs/final/R1.cfg) (set your own lab password in place of
the placeholder), then run `crypto key generate rsa modulus 2048`. Wait 1–2 minutes and check
`show platform software yang-management process` — all processes should be *Running*.

**Task 2 — Automation host.**

```bash
python3 -m venv ~/venv-netauto && source ~/venv-netauto/bin/activate
pip install -r scripts/requirements.txt
ansible-galaxy collection install -r ansible/requirements.yml
export RESTCONF_HOST=10.0.99.1 RESTCONF_USER=netadmin
read -rs RESTCONF_PASSWORD && export RESTCONF_PASSWORD
```

**Task 3 — Trust the router certificate.** IOS-XE creates a self-signed certificate for HTTPS.
Export it once and point the scripts at it:

```bash
openssl s_client -connect 10.0.99.1:443 -showcerts </dev/null 2>/dev/null \
  | openssl x509 -outform PEM > r1-cert.pem
export RESTCONF_VERIFY=$PWD/r1-cert.pem
```

If the certificate's subject does not match the IP address, hostname verification fails; in that case
issue a proper certificate from your lab CA, or — in an isolated lab only — `export RESTCONF_VERIFY=false`
(the script prints a warning).

**Task 4 — Read with GET.**

```bash
cd scripts
python3 restconf_interfaces.py
python3 restconf_interfaces.py --json | head -40
```

Identify in the JSON: objects, arrays, keys with module prefixes (`ietf-interfaces:`), booleans.

**Task 5 — Create and delete with PUT/DELETE.**

```bash
python3 restconf_loopback.py create --number 100 --ip 10.0.0.100 --dry-run   # inspect the body
python3 restconf_loopback.py create --number 100 --ip 10.0.0.100             # HTTP 201
python3 restconf_loopback.py create --number 100 --ip 10.0.0.100             # HTTP 204 (idempotent)
python3 restconf_interfaces.py                                               # Loopback100 listed
python3 restconf_loopback.py delete --number 100                             # HTTP 204
```

On R1, `show running-config interface Loopback100` and `show logging` (`%SYS-5-CONFIG_P: Configured
programmatically by process ... from console as netadmin`) confirm the change.

**Task 6 — Ansible facts.**

```bash
cd ../ansible
export IOS_USER=netadmin
read -rs IOS_PASSWORD && export IOS_PASSWORD
ansible-inventory -i inventory.yml --graph
ansible-playbook -i inventory.yml facts.yml
```

**Task 7 — Ansible configuration (idempotency).**

```bash
ansible-playbook -i inventory.yml config.yml --check --diff   # preview
ansible-playbook -i inventory.yml config.yml                  # changed=4 (first run)
ansible-playbook -i inventory.yml config.yml                  # changed=0 (second run)
```

**Task 8 — Map it to the blueprint.** Fill in: which steps were Create/Read/Update/Delete; which HTTP
status codes you saw; which files were JSON and which YAML; why Ansible is "agentless".

## 9. Verification

| Check | Expected result |
|---|---|
| `show platform software yang-management process` | confd, nesd, syncfd, ncsshd, dmiauthd, nginx … Running |
| `show ip http server secure status` | HTTP secure server status: Enabled, port 443 |
| `restconf_interfaces.py` | Device R1, GigabitEthernet1/2/3 listed with addresses |
| `restconf_loopback.py create` twice | HTTP 201 then HTTP 204 |
| `restconf_loopback.py delete` | HTTP 204; Loopback100 gone from `show ip interface brief` |
| `facts.yml` | Hostname R1, version 17.x, L3 interface list |
| `config.yml` second run | `changed=0` in the play recap |
| Wrong password exported | Script exits with HTTP 401 hint; Ansible "Authentication failed" |

## 10. Expected Output

Representative output:

```text
$ python3 restconf_interfaces.py
Device: R1  (3 configured interfaces)
Interface             Enabled  IPv4 address        Description
GigabitEthernet1      True     10.0.99.1/24        MGMT 10.0.99.0/24 - automation host AUTO1
GigabitEthernet2      True     10.0.10.1/24        LAN 10.0.10.0/24
GigabitEthernet3      False    -
```

```text
$ python3 restconf_loopback.py create --number 100 --ip 10.0.0.100
create Loopback100: HTTP 201 (created)
$ python3 restconf_loopback.py create --number 100 --ip 10.0.0.100
create Loopback100: HTTP 204 (updated/removed)
```

```json
{
  "ietf-interfaces:interfaces": {
    "interface": [
      {
        "name": "GigabitEthernet1",
        "description": "MGMT 10.0.99.0/24 - automation host AUTO1",
        "type": "iana-if-type:ethernetCsmacd",
        "enabled": true,
        "ietf-ip:ipv4": {"address": [{"ip": "10.0.99.1", "netmask": "255.255.255.0"}]},
        "ietf-ip:ipv6": {}
      }
    ]
  }
}
```

```text
$ ansible-playbook -i inventory.yml config.yml
PLAY [Apply management baseline to IOS-XE] *************************************
TASK [Configure NTP servers] ***************************************************
changed: [R1] => (item=10.0.99.100)
TASK [Configure syslog destination and level] **********************************
changed: [R1]
TASK [Describe the LAN interface] **********************************************
changed: [R1]
TASK [Set the login banner] ****************************************************
changed: [R1]
...
PLAY RECAP *********************************************************************
R1 : ok=6    changed=4    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
```

## 11. Troubleshooting Scenarios

**Fault A — RESTCONF returns 401/403**

- *Break it:* on R1 `no aaa authorization exec default local`.
- *Symptoms:* scripts exit with `HTTP 401 Unauthorized` or `403`; SSH still works for the CLI.
- *Diagnose:* `show running-config | section aaa`; `debug restconf` / `show logging` for authorization failures.
- *Root cause:* RESTCONF (via the DMI) requires exec authorization for a privilege-15 user.
- *Fix:* `aaa authorization exec default local`.

**Fault B — HTTP 400 on PUT**

- *Break it:* edit `build_body()` so the body name is `"Loopback101"` while the URI is `interface=Loopback100`
  (or remove the `ietf-interfaces:` prefix from the top-level key).
- *Symptoms:* `HTTP 400 Bad Request: malformed request body or URI/body key mismatch`; the body explains
  which element is invalid.
- *Diagnose:* run with `--dry-run` and compare the JSON with the URI; GET an existing interface to see the exact format.
- *Root cause:* in RESTCONF the list key in the URI must match the key in the payload, and top-level
  nodes need the module prefix.
- *Fix:* restore the original body.

**Fault C — HTTPS not available**

- *Break it:* `no ip http secure-server`.
- *Symptoms:* `Connection error: ... Connection refused`.
- *Fix:* `ip http secure-server` (and keep `no ip http server`).

**Fault D — Ansible never becomes idempotent**

- *Break it:* in `config.yml` change the syslog line to `logging 10.0.99.100` (old abbreviated syntax).
- *Symptoms:* every run reports `changed`, because IOS stores the command as `logging host 10.0.99.100`
  and `ios_config` compares text lines.
- *Fix:* write lines exactly as `show running-config` displays them, or use resource modules
  (`cisco.ios.ios_logging_global`) that compare structured data.

## 12. Final Solution

R1 runs AAA with local authentication and exec authorization, SSH v2, HTTPS only (restricted to the
management subnet), RESTCONF and NETCONF. The Python scripts read and modify the device through the
`ietf-interfaces` and `Cisco-IOS-XE-native` YANG models with env-var credentials, verified TLS and timeouts;
the Ansible playbooks gather facts and enforce an idempotent baseline. Files:
[R1.cfg](configs/final/R1.cfg) · [scripts/](scripts/restconf_interfaces.py) · [ansible/](ansible/config.yml).

## 13. Lessons Learned

- RESTCONF is "REST over YANG": the URI is the YANG path, the verbs are CRUD, the payload is JSON or XML.
- Treat credentials as secrets in automation too: environment variables, `getpass` or Ansible Vault — never in code or inventory.
- Always set timeouts and verify TLS; disable verification only in an isolated lab and know why.
- PUT is idempotent and replaces; PATCH merges; POST fails if the resource exists.
- Ansible's value is idempotency plus `--check --diff`: you see the change before you make it.
- CCNA v2.0 expects you to *use* these tools; running and modifying the playbooks here is good preparation.

> **ملاحظة:** لا تضع كلمات المرور داخل السكربتات أو ملفات الـ Inventory؛ استخدم متغيرات البيئة أو Ansible Vault.

## 14. Cleanup and Reset

1. **Remove the objects the scripts and playbooks created:**

   ```bash
   python3 scripts/restconf_loopback.py delete --number 100
   ```

   On R1 remove what `ansible/config.yml` pushed (or let a rollback do it — see Lab 15-02):

   ```text
   no ntp server 10.0.99.100
   no logging host 10.0.99.100
   no banner login
   interface GigabitEthernet2
    no description
   ```

2. **Disable the APIs** if the router is reused for a non-automation lab: `no restconf`, `no netconf-yang`,
   `no ip http secure-server`, then `write memory`.
3. **Full reset:** `write erase` and `reload` without saving (the Catalyst 8000V keeps its installed packages).
4. **Automation host:** `unset RESTCONF_USER RESTCONF_PASSWORD IOS_USER IOS_PASSWORD`, delete any exported router certificate
   used for `RESTCONF_VERIFY`, and remove the virtual environment (`rm -rf .venv`) and Ansible collections installed only for
   this lab (`ansible-galaxy collection list` to find them under `~/.ansible/collections`).
5. **Emulator project:** stop, wipe and delete the CML lab, or delete the GNS3/EVE-NG project (GNS3: GUI or the **Delete**
   button of `python3 tools/gns3_launcher.py`).
