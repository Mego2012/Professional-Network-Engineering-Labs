# Running Every Lab in GNS3

All **94 labs and projects** in this academy can be built in GNS3 with one
command. [`tools/gns3_lab.py`](../../tools/gns3_lab.py) reads a lab's `lab.yaml`,
creates the GNS3 project through the GNS3 REST API (nodes, adapters, switch
ports, cables), starts the devices and pastes the lab configs over each
device's console.

> **بالعربية:** أداة `tools/gns3_lab.py` تبني أي مختبر في GNS3 تلقائياً من ملف `lab.yaml`:
> تنشئ المشروع والأجهزة والكابلات، ثم تشغّل الأجهزة وتحمّل الإعدادات عبر الـ console.
> تحتاج فقط إلى خادم GNS3 مع images أجهزة Cisco (من اشتراك CML) و images ويندوز/لينكس للمختبرات التي تستخدمها.

## 0. The easy way: the GNS3 Lab Launcher (dashboard)

![GNS3 Lab Launcher](images/gns3-launcher.png)

[`tools/gns3_launcher.py`](../../tools/gns3_launcher.py) is a local web dashboard built around **the devices you
actually have installed in GNS3**:

```bash
pip install pyyaml
python3 tools/gns3_launcher.py --server http://<gns3-vm-ip>:80
# your browser opens http://127.0.0.1:8765
```

| Area | What it does |
|---|---|
| **Labs** | All 94 labs and projects, filterable by track and status. Each lab shows **Ready** (every device installed), **Runs with substitute** (e.g. IOU/IOL instead of IOSv), or **Device missing** (names the missing device and the appliance to import) |
| **Run lab** | Builds the project in GNS3, starts it, waits for boot and loads the starting configs (or none, for labs you build from scratch) |
| **Load solution** | Pastes the full solution configs into a running lab |
| **Start / Stop / Delete / Nodes** | Controls the GNS3 project. *Nodes* lists every device with its status and `telnet` console address |
| **Installed devices** | The device classes the labs need, which of your templates is used for each, and a dropdown to choose a template manually (saved in `~/.config/academy-gns3/overrides.json`) |
| **Log** | Live progress of every action, with GNS3's own error messages |

Arabic and English interface (toggle in the header), light and dark mode.

> **بالعربية — طريقة التشغيل:**
> 1. شغّل GNS3 و GNS3 VM، واستورد الأجهزة المتوفرة لديك.
> 2. نفّذ `python3 tools/gns3_launcher.py --server http://<عنوان-GNS3-VM>:80`
> 3. تفتح لوحة التحكم في المتصفح: كل مختبر يظهر بحالته: **جاهز**، أو **يعمل ببديل**، أو **ينقصه جهاز**.
> 4. اضغط **تشغيل المختبر**: يُبنى المشروع في GNS3 وتُشغَّل الأجهزة وتُحمَّل إعدادات البداية تلقائياً.
> 5. من تبويب **الأجهزة المثبتة** يمكنك اختيار القالب المستخدم لكل نوع جهاز يدوياً.

**Security.** The dashboard listens on 127.0.0.1 only, rejects requests whose `Host` is not local
(protection against DNS rebinding), and requires a custom header on every action. Your GNS3 password and
lab secret stay in memory and are never written to disk.

### Using the devices you already have (IOU/IOL fallback)

Many GNS3 users run **IOU/IOL** (IOS on Linux) instead of IOSv. When a lab needs a device that is not
installed, the tool uses a substitute that is (see `fallbacks` in
[`tools/gns3-templates.yaml`](../../tools/gns3-templates.yaml)):

| Lab device | Substitute, in order |
|---|---|
| IOSv router | IOU L3 |
| IOSvL2 switch | IOU L2 |
| Catalyst 8000V / CSR1000v | IOU L3, then IOSv |
| Catalyst 9000v | IOU L2, then IOSvL2 |

With a substitute, the cables are mapped to the substitute's ports, and the interface names **inside the configs**
are rewritten during the push: IOSv `GigabitEthernet0/5` becomes IOU `Ethernet1/1`, Cat8000v `GigabitEthernet2`
becomes IOSv `GigabitEthernet0/1`. On a real GNS3 2.2.61 server, all 45 substituted ports checked carried exactly the
interface name written into the configs. IOU needs a valid IOU licence (`iourc`) in GNS3. A few
platform-specific commands may be rejected by a substitute, and the log lists every rejected line.

## 1. What you need

| Item | Where to get it | Needed for |
|---|---|---|
| GNS3 2.2.x GUI + **GNS3 VM** (VMware Workstation, VirtualBox or Hyper-V) | [gns3.com](https://www.gns3.com/software/download) (free) | everything. The GNS3 VM provides QEMU/KVM, Dynamips (built-in switch) and the NAT node |
| Cisco IOSv 15.9(3)M | Cisco Modeling Labs (CML) reference images (licensed) | routers in CCNA/ENCOR/ENARSI/projects |
| Cisco IOSvL2 15.2 | CML reference images | switches and multilayer switches |
| Cisco Catalyst 8000V 17.x (or CSR1000v 17.3) | CML or software.cisco.com (Cisco account) | ENCOR 10, 11, 14, 17, 18, 19, 20; CCNA 17 |
| Cisco Catalyst 9000v | CML (licensed) | windows lab 03-03 (802.1X switch) |
| Cisco Catalyst 9800-CL | software.cisco.com | CCNA 11, ENCOR 13 (wireless controller) |
| Windows Server 2022/2025 and Windows 11 evaluation | Microsoft Evaluation Center (180-day evaluations) | Windows Server track, projects 01–04 and 07–10 |
| Ubuntu Server 24.04 (cloud image) or a Docker template | ubuntu.com / GNS3 marketplace | Linux servers (syslog, RADIUS, automation hosts) |
| Python 3.10+ with PyYAML on the machine that runs the tool | `pip install pyyaml` | the build tool |

Import the images with the GNS3 marketplace appliances (*File → Import appliance*):
`cisco-iosv`, `cisco-iosvl2`, `cisco-c8000v` (or `cisco-csr1000v`), `cisco-cat9kv`,
`cisco-c9800cl`, `windows-server`, `windows`, `ubuntu-cloud`. Run `python3 tools/gns3_lab.py plan <lab>`
to see exactly which template classes a lab needs.

**Template names do not have to match exactly.** The tool finds templates by
regular expression (e.g. any template whose name contains `IOSvL2`). See
[`tools/gns3-templates.yaml`](../../tools/gns3-templates.yaml), or force a
specific template with `--template iosv="My IOSv 15.9"`.

## 2. Build a lab

```bash
git clone https://github.com/Mego2012/Professional-Network-Engineering-Labs.git
cd Professional-Network-Engineering-Labs
pip install pyyaml

# 1) Offline check: which templates, adapters and cables will be used
python3 tools/gns3_lab.py plan ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking

# 2) Build, start, and load the lab's STARTING configs (configs/initial)
export GNS3_SERVER=http://192.168.56.101:80      # GNS3 VM address shown in the GNS3 GUI
python3 tools/gns3_lab.py build ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking \
        --push-configs
```

Then open GNS3. The project `ccna-lab-06-01-vlans-trunking` is there, wired as
in section 4 of the lab README and running. Follow sections 8–11 of the README.

| Option | Effect |
|---|---|
| `--configs initial` (default) | Load `configs/initial/*` (the lab's starting point, sometimes with deliberate faults). Devices without an initial config boot blank |
| `--configs final` | Load the complete solution (`configs/final/*`, or `configs/*.cfg` in projects) |
| `--configs none` | Build only; configure everything yourself |
| `--start` | Start the nodes without pushing configs |
| `--push-configs` | Start the nodes, wait for each device to boot (up to `--boot-timeout`, default 600 s), then paste its config |
| `--replace` | Delete and rebuild a project with the same name |
| `--user` / `$GNS3_USER`, `$GNS3_PASSWORD` | GNS3 server authentication, if enabled |
| `--template CLASS=NAME` | Use an exact template for a class (`iosv`, `iosvl2`, `iosxe`, `cat9kv`, `c9800cl`, `iou-l3`, `iou-l2`, `windows-server`, `windows-client`, `linux`) |

Push configs again later (for example after a slow first boot):

```bash
python3 tools/gns3_lab.py push projects/02-medium-enterprise-network --configs final
```

### Secrets

The committed configs contain the placeholder `CHANGE_ME_LAB_ONLY`. While
pushing, the tool replaces it **in memory** with your own lab secret from
`$LAB_SECRET`, or asks for it. Nothing is written back to the repository.

## 3. How the tool maps a lab to GNS3

| lab.yaml | GNS3 |
|---|---|
| IOSv router `GigabitEthernet0/N` | adapter *N* of an IOSv node |
| IOSvL2 switch `GigabitEthernetA/P` | adapter *A×4+P* (Gi0/0 … Gi3/3 = adapters 0 … 15) |
| Cat8000v / CSR1000v / 9800-CL `GigabitEthernetN` | adapter *N−1* |
| Cat9000v `GigabitEthernet1/0/N` | adapter *N* (Gi0/0 = adapter 0) |
| VPCS / PC `eth0` | VPCS node |
| Hyper-V / VMware virtual switch (`port1`, `vlan100`, `trunk`) | built-in **Ethernet switch**, `vlanN` → access port in VLAN N, `trunk` → 802.1Q port |
| `type: cloud` (Internet) | built-in **NAT** node (Internet access through the GNS3 VM) |
| Windows / Linux NICs (`Ethernet`, `Mgmt`, `iSCSI-A`, `eth1`) | adapters in order of first use (`ethN` → adapter N). The plan prints the mapping so you know which GNS3 NIC is which |
| One interface cabled to several devices (a shared segment) | an extra Ethernet switch `SEG-…` joins the segment |
| `Tunnel…`, `Loopback…`, wireless `radio`/`wlan` links | not cables: skipped (tunnels come up over the routed path) |
| Physical access points | not emulated (see limitations) |

Adapters are added to QEMU nodes automatically when a lab needs more than the template default.

## 4. Verified behaviour

The repository's CI checks, on every push:

- `python3 tools/gns3_lab.py plan --all`: **all 94 labs and projects map** (589 GNS3 nodes, 592 cables; 7 non-cable links skipped).
- Unit tests ([`tools/test_gns3_lab.py`](../../tools/test_gns3_lab.py)): interface mapping, REST calls against a fake
  GNS3 API, and config pushing against a fake IOS console (setup dialog, enable, banners, rejected lines, SSH keys, `write memory`).

It was also run against a **real GNS3 server 2.2.61** (installed from PyPI):

- The tool created **57** of the first 82 projects completely (the Veeam and Kaspersky labs were added later and checked by `plan`). GNS3's stored nodes, ports and cables matched the plan exactly.
- The other 25 need the built-in Ethernet switch or NAT node. That test server had no Dynamips or libvirt, which the official GNS3 VM provides.
  Their switch payloads were validated against GNS3's own JSON schema.

**Not verified here:** booting Cisco images and pushing configs to real IOS. That needs licensed images.
The console logic is written for IOS 15.x / IOS-XE 17.x consoles but has only been exercised against the fake console.
Please report results, see [CONTRIBUTING.md](../../CONTRIBUTING.md#reporting-emulator-test-results).

## 5. Resources

| Lab size | Typical nodes | GNS3 VM RAM |
|---|---|---|
| CCNA lab | 2–8 IOSv/IOSvL2 + VPCS | 4–6 GB |
| CCNP lab | 4–10 IOSv/IOSvL2 (+ Cat8000v) | 8–12 GB (Cat8000v needs 4 GB each) |
| Windows Server lab | 2–5 Windows VMs + switch | 8–20 GB |
| Projects 04, 09, 10 | 17–23 nodes incl. Windows | 32–48 GB (trim access switches/clients if needed) |

Nested virtualization (Hyper-V lab 04-04 and clustering lab 04-05 inside Windows QEMU VMs)
requires KVM nested virtualization enabled on the GNS3 VM host.

## 6. Limitations

| Lab | Limitation in GNS3 | What to do |
|---|---|---|
| CCNA 11-01, ENCOR 13-01 | Access points and Wi-Fi clients cannot be emulated | WLC (9800-CL), switch and RADIUS parts run in GNS3. Join a physical AP via a GNS3 *Cloud* node, or use Packet Tracer for the RF part |
| ENCOR 11-01 (SD-WAN) | Controllers (SD-WAN Manager/Validator/Controller) need licensed images | The underlay and edge routers build in GNS3; controller steps use Cisco dCloud / DevNet Sandbox, as the lab explains |
| ENCOR 12-01, 17-01 | Catalyst Center is not available as an image | Lab uses the IS-IS/LISP underlay in GNS3 plus the DevNet sandbox over the NAT node |
| Windows labs | Windows images are not included | Import Windows Server/11 evaluation images. Windows configuration is done with the lab's `scripts/*.ps1`, not over the console |
| All | Device boot time | IOSv ≈ 1–2 min, Cat8000v ≈ 5–8 min. Raise `--boot-timeout` on slow hosts |

## 7. Troubleshooting the build

| Message | Fix |
|---|---|
| `missing GNS3 templates on the server: iosvl2 …` | Import the named appliance, or pass `--template iosvl2="<your template name>"` |
| `Could not find Dynamips` / `NAT interface virbr0 is missing` | Use the GNS3 VM as the compute (not a bare local server) |
| `device did not reach the privileged prompt` | The device is still booting: run `push` again, or raise `--boot-timeout` |
| `enable asks for a password` | The device already has a config: wipe it (`write erase` + reload) or rebuild with `--replace` |
| `… rejected: <line>` | That command is not supported by your image version. Check the lab README's platform notes |
