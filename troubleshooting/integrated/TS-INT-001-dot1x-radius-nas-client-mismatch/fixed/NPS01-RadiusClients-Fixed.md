# NPS01 RADIUS clients — fixed state (`Get-NpsRadiusClient`)

| Name | Address | Enabled | Vendor | Shared secret |
|---|---|---|---|---|
| ASW1 | **10.0.99.11** (= `ip radius source-interface Vlan99`) | True | Cisco | Identical to ASW1 (value held in the password vault; shown in configs only as CHANGE_ME_LAB_ONLY) |
| WLC1 | 10.0.99.20 | True | Cisco | Matches WLC1 |

Alternative for larger estates: one RADIUS client per management **subnet**
(10.0.99.0/24) with a per-subnet secret (address-range clients require Windows Server Datacenter edition), so replacing a switch does not need an NPS
change.
