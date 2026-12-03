# Running the Labs in Cisco Modeling Labs (CML)

CML is Cisco's own emulator and the **legal** source of Cisco images.
[`tools/cml_lab.py`](../../tools/cml_lab.py) turns any lab's `lab.yaml` into a CML
topology file **with every device's configuration embedded** (day-0 config), so
the devices boot already configured. No console automation is needed.

> **بالعربية:** أداة `tools/cml_lab.py` تحوّل أي مختبر إلى ملف CML جاهز للاستيراد يحتوي إعدادات كل جهاز،
> فتُقلع الأجهزة مُعدّة مسبقاً. تعمل مع **CML-Free المجاني** (صور IOL، بحد 5 أجهزة) ومع CML Personal/Enterprise.

## 1. Which CML edition?

| Edition | Cost | Images | Node limit | Labs that fit |
|---|---|---|---|---|
| **CML-Free** (CML 2.8+) | Free, Cisco account | IOL (router), IOL-L2 (switch), ASAv, Alpine/Ubuntu/desktop hosts | 5 running nodes | **57 of 94**: Kaspersky 6/6, Veeam 5/6, ENARSI 9/10, Windows 18/22, ENCOR 11/20, CCNA 8/20 (projects need more nodes) |
| **CML Personal** | Paid yearly licence | + IOSv, IOSvL2, Catalyst 8000V, IOS-XRv, NX-OSv, … | 20 nodes | all labs; 8 of 10 projects (all except 04 and 10, which need 23 nodes) |
| **CML Enterprise** | Paid | all reference images | licence-based | all labs and projects |

Check the current edition details on [developer.cisco.com/modeling-labs](https://developer.cisco.com/modeling-labs/).
Hosts such as Alpine count toward the CML-Free limit. Unmanaged switches and external connectors are counted as free by this tool.
See which labs fit with:

```bash
python3 tools/cml_lab.py plan --all --profile free
```

## 2. Profiles

| Profile | Use with | What changes |
|---|---|---|
| `standard` (default) | CML Personal / Enterprise | IOSv → `iosv`, IOSvL2 → `iosvl2`, Cat8000v → `cat8000v` |
| `free` | CML-Free | Routers → **IOL** (`iol-xe`), switches → **IOL-L2** (`ioll2-xe`). Interface names are rewritten **in the topology and inside the configs**: `GigabitEthernet0/N` → `Ethernet0/N` (Gi0/4 → Ethernet1/0), IOSvL2 `GigabitEthernetA/P` → `EthernetA/P`, Cat8000v `GigabitEthernetN` → `Ethernet((N-1)/4)/((N-1)%4)` |

Other mappings (both profiles): PCs → `alpine`, Linux servers → `ubuntu`, Internet cloud → `external_connector` (NAT),
simple virtual switches → `unmanaged_switch`, multi-VLAN/trunked virtual switches → an IOSvL2/IOL-L2 switch with an
auto-generated VLAN config. Windows servers need a Windows node definition you create yourself (CML ships none).

## 3. Use it

**Option A: import a file in the CML web UI**

```bash
pip install pyyaml
python3 tools/cml_lab.py export ccna/10-ospf/labs/ccna-lab-10-01-single-area-ospfv2 --profile free --configs initial
# -> cml-export/ccna-lab-10-01-single-area-ospfv2.cml.yaml   (CML Dashboard -> Import)
```

Exported files keep the `CHANGE_ME_LAB_ONLY` placeholder unless you pass `--secret-env LAB_SECRET`.
`cml-export/` is ignored by Git.

**Option B: upload and start through the CML API**

```bash
export CML_SERVER=https://192.168.1.50 CML_USER=admin
python3 tools/cml_lab.py import ccna/10-ospf/labs/ccna-lab-10-01-single-area-ospfv2 --profile free --start
```

The tool asks for the CML password (or reads `$CML_PASSWORD`) and your lab secret (`$LAB_SECRET`). It logs in
(`POST /api/v0/authenticate`), **checks that every node definition the lab needs exists on your server**
(`GET /api/v0/node_definitions`), imports the topology (`POST /api/v0/import`) and starts it
(`PUT /api/v0/labs/{id}/start`). These are the endpoints used by Cisco's official `virl2_client` library.
A lab CML with a self-signed certificate needs `--insecure`.

| Option | Effect |
|---|---|
| `--configs initial` (default) / `final` / `none` | Starting configs (sometimes with deliberate faults), full solution, or blank devices |
| `--profile free` | CML-Free images (IOL / IOL-L2) |
| `--definitions FILE` | Your own node-definition mapping (default [`tools/cml-node-definitions.yaml`](../../tools/cml-node-definitions.yaml)) |

## 4. What is verified, and what is not

- **Verified from published sources:** the topology file structure (keys, interface/link format, `configuration`
  as day-0 config) matches the topology files Cisco publishes in
  [CiscoDevNet/cml-community](https://github.com/CiscoDevNet/cml-community). The node IDs `iosv`, `iosvl2`, `csr1000v`, `alpine`,
  `desktop`, `unmanaged_switch` and `external_connector` come from those files. The API endpoints come from the official
  `virl2_client` library (v2.11).
- **Checked in CI on every push:** all 94 labs and projects generate a consistent topology in both profiles: unique IDs, contiguous slots,
  every link referencing existing interfaces, and no interface used twice. The 251 configs converted to IOL naming pass the config lint.
  The import flow is tested against a simulated CML API.
- **Not verified (no CML server available here):** importing into a real CML, and the IDs `iol-xe`, `ioll2-xe`, `cat8000v`,
  `cat9000v-uadp`, `cat9800` and `ubuntu`. If your server uses different IDs, `import` says which are missing; edit
  `tools/cml-node-definitions.yaml` to match. IOL supports nearly all IOS features used in the labs, but a few
  hardware-specific commands may be rejected. Please report what you find.

## 5. Images: legal sources only

Use the reference-platform images that come with your CML edition. Do not use Cisco images downloaded from
third-party sites: Cisco's licence does not permit redistribution, and such files can be tampered with.
