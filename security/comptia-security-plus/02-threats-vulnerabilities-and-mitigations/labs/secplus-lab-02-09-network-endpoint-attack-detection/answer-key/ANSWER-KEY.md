# Answer Key — Lab 02-09

## Faults in `rules/broken.rules`

`broken.rules` loads **10 of 12** rules and produces **6** alerts (9209002, 003, 005, 006, 008, 011). The reference
rules load 12 of 12 and produce **12** alerts, one per SID 9209001–9209012.

| SID | Fault | Why it misses | Fix |
|---|---|---|---|
| 9209001 | Source `[10.2.10.1]` instead of `![10.2.10.1]` | The rule matches offers from the *authorised* server only — the opposite of "rogue" | Negate the authorised DHCP server(s) |
| 9209004 | `flow:to_server` | The `RFB 003.008` banner is sent **by the server** first | `flow:from_server,established` |
| 9209007 | Function-code `offset:6` | Modbus/TCP: 7-byte MBAP header (transaction 2, protocol 2, length 2, unit 1), so the function code is at offset **7**; offset 6 is the unit id (`01`) | `offset:7; depth:1` (or enable the Modbus app-layer parser and use `modbus: function 5`) |
| 9209009 | `track by_dst` | 40 targets × 1 SYN each never reaches 25 per destination; fan-out is a property of the **source** | `track by_src` |
| 9209010 | `http.uri` with `flow:from_server` | **Rule not loaded**: `mixes keywords with conflicting directions`; the EICAR string is in the response body anyway | `file.data` (response body / file data) |
| 9209012 | `sid:9209011` (duplicate) | **Rule not loaded**: `Duplicate signature` — the beacon goes undetected and the engine still starts | Unique SID 9209012; always read start-up errors and the "rules failed" counter |

## Correlation answers

| Network evidence | Endpoint evidence | Security+ topic |
|---|---|---|
| ARP duplicate for 10.2.10.1 (frame 2), rogue DHCP + DNS from 10.2.10.199 | PI-ROGUE on Gi1/0/14 with a locally administered MAC | On-path (ARP spoofing), DNS attack/cache poisoning, rogue device; network-based vector |
| VNC, SSHv1 banner, Telnet to 10.2.99.2 from 10.2.10.66 | CL3: malicious USB (HID "storage device"), hidden PowerShell typed at 900 chars/s, scanner | External media (malicious USB) → endpoint → remote access / infrastructure devices; protocol downgrade |
| Modbus write single coil 10.2.10.66 → PLC 10.2.50.10 | same CL3 | OT-based vector |
| MQTT 10.2.40.23 → 198.51.100.90:1883 | — | IoT sensor, cleartext, data leaving the network |
| SMB fan-out from 10.2.10.77 | CL7 `svch0st.exe` unsigned in C:\Users\Public | Worm, malicious process (IoC) |
| EICAR via HTTP to 10.2.10.40; beacon every 60 s | CL4: certutil download (living off the land), AV hit with the **same SHA-256**, rundll32 beacon | Malware delivery, hash IoC, LOLBins, beaconing |
| RDP brute force from 198.51.100.20; spraying from 203.0.113.50 | — | Credential attacks (brute force, password spraying) |
| wifi.pcap: CORP-WIFI from BSSID 02:00:00:11:22:33 **without privacy**; 50 deauth frames spoofing the real AP | — | Evil twin / rogue AP, deauthentication (RF, signal-based; wireless vulnerability) |

The SHA-256 `275a021b…51fd0f` of the object exported from the capture equals the AV detection on CL4 — that one
hash ties the network and the endpoint evidence together.
