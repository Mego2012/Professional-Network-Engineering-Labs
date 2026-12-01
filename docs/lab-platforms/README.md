# Lab Platforms

Every lab declares its supported platforms in `lab.yaml`. **Every lab and project
builds in GNS3 with one command**: see [gns3.md](gns3.md). This academy ships
**configurations and machine-readable topologies**, not proprietary project
files: `.pkt` (Packet Tracer), `.gns3` and `.unl` (EVE-NG) files depend on
locally licensed images and application versions, so they cannot be generated
legitimately here. Each guide below explains how to build a lab from
`lab.yaml` + `configs/` in minutes.

| Platform | Best for | Licensing | Guide |
|---|---|---|---|
| Cisco Packet Tracer | CCNA fundamentals, wireless basics | Free with a Cisco Networking Academy (NetAcad) account | [packet-tracer.md](packet-tracer.md) |
| **GNS3 (recommended)** | **All 82 labs and projects, built automatically by `tools/gns3_lab.py`** | GNS3 is free (GPL); Cisco images need a legal source (CML subscription) | [gns3.md](gns3.md) |
| EVE-NG | Large multi-vendor topologies, projects | Community edition free; images licensed separately | [eve-ng.md](eve-ng.md) |
| **Cisco Modeling Labs (CML)** | **Legal Cisco images. All labs export automatically (`tools/cml_lab.py`); 46 labs fit the free edition** | **CML-Free** (5 nodes, IOL images) or paid Personal/Enterprise | [cml.md](cml.md) |
| VMware Workstation | Windows Server labs, nested emulators | Workstation Pro is free for personal use since 2024 | [vmware-workstation.md](vmware-workstation.md) |
| VirtualBox | Windows Server labs on any host | Free (GPLv3) | [virtualbox.md](virtualbox.md) |
| Hyper-V | Windows Server labs on Windows hosts | Included with Windows Pro/Enterprise/Server | [hyper-v.md](hyper-v.md) |

## Image naming used in `lab.yaml`

| `image` value | Where to get it | Interface naming |
|---|---|---|
| IOSv 15.9 | CML reference platform images | `GigabitEthernet0/0`–`0/3` |
| IOSvL2 15.2 | CML reference platform images | `GigabitEthernet0/0`–`3/3` |
| CSR1000v 17.3 / Catalyst 8000v 17.x | CML or Cisco software download (account required) | `GigabitEthernet1`–`n` |
| Catalyst 2960 / ISR 4331 (PT) | Built into Packet Tracer | `FastEthernet0/1`, `GigabitEthernet0/0/0` |
| Windows Server 2022/2025 | Microsoft Evaluation Center (180-day evaluation) | `Ethernet0` (VMware), `Ethernet` (Hyper-V) |

## Resource planning

| Lab size | Devices | RAM (IOSv/IOSvL2) | Recommendation |
|---|---|---|---|
| Small CCNA lab | 2–6 | 2–4 GB | Laptop, Packet Tracer or GNS3 |
| CCNP lab | 4–10 | 4–8 GB | GNS3 VM / EVE-NG, 16 GB host |
| Enterprise project | 15–30 | 12–24 GB | EVE-NG/CML server, 32 GB+ host |
| Windows Server lab | 2–5 VMs | 2–4 GB per VM | Hyper-V/VMware, SSD, 16–32 GB host |

## Loading configs

1. Start the device and wait for the prompt.
2. `enable` → `configure terminal`.
3. Paste the file from `configs/final/<HOSTNAME>.cfg` (or `configs/initial/` to start a lab).
4. Generate SSH keys (`crypto key generate rsa modulus 2048`), which are never stored in text configs.
5. Replace every `CHANGE_ME_LAB_ONLY` with your own lab secret, then `copy running-config startup-config`.

For bulk loading, see [automation/](../../automation/README.md) (Netmiko / Ansible).
