# NPS01 RADIUS clients — broken state (`Get-NpsRadiusClient`)

| Name | Address | Enabled | Vendor | Shared secret |
|---|---|---|---|---|
| ASW1 | **10.0.99.12** (address of the decommissioned switch) | True | Cisco | Differs from the key configured on ASW1 |
| WLC1 | 10.0.99.20 | True | Cisco | Matches WLC1 |

Network policy `Wired-802.1X-Staff`: conditions NAS Port Type = Ethernet, Windows
Groups = `CORP\GG-Wired-Staff`; authentication PEAP-MSCHAPv2 (server certificate
`nps01.corp.example.com`); no changes needed — it is never reached in the broken state.
