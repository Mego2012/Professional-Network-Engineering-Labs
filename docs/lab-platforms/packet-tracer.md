# Building Labs in Cisco Packet Tracer

Packet Tracer is a simulator, not an emulator: it implements a subset of IOS
commands. It is ideal for CCNA but not for most CCNP labs.

## Requirements

- Packet Tracer 8.2 or later (free download with a Cisco Networking Academy account).

## Device and interface mapping

| `lab.yaml` image | Packet Tracer device | Interface translation |
|---|---|---|
| IOSvL2 | 2960-24TT (L2) or 3650-24PS (L3) | `Gi0/0` → `Gi0/1` (uplink), `Gi0/1`… → `Fa0/1`… |
| IOSv | ISR 4331 or 2911 | `Gi0/0` → `Gi0/0/0` (4331) or `Gi0/0` (2911) |
| VPCS / Linux host | PC-PT / Server-PT | Configure in *Desktop → IP Configuration* |
| Cisco 9800 WLC | WLC-2504 + LAP-PT / 3702i | GUI-based; see the wireless module |

## Commands that differ or are missing

| Command | Packet Tracer behaviour |
|---|---|
| `switchport trunk encapsulation dot1q` | Rejected on 2960 (supports 802.1Q only); accepted on 3560/3650 |
| `enable algorithm-type scrypt secret …` | Not supported; use `enable secret …` |
| `username … algorithm-type scrypt secret …` | Use `username … secret …` |
| `ip ssh version 2` | Supported after `crypto key generate rsa` |
| Advanced BGP/MPLS/DMVPN/QoS (MQC), NETCONF/RESTCONF | Not supported or partial: use GNS3/EVE-NG/CML |

When a lab lists `packet-tracer` in `platforms`, its README calls out any such
substitutions. The academy does **not** include `.pkt` files. Build the topology
from section 4 of the lab README and paste the configs (after the substitutions above).
