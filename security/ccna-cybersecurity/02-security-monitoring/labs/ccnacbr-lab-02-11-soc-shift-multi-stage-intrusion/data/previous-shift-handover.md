# Handover — early shift to afternoon shift (2026-12-21, 13:00–14:00 UTC)

Fictional lab document. It contains conclusions that may be wrong — verify every one.

1. 13:50 — SYN flood against SHOP-WEB01 from 10.20.99.70. Looks like a DDoS. **Raised P1, paged the web team.**
2. 13:16 onward — PC-HR03 talks to `telemetry-sync.example` every two minutes. Name says telemetry, probably Windows/Office telemetry. **Closed as benign.**
3. 13:25 — the gateway's MAC address changed. Network team installed an HA pair last month, probably a failover. **No action.**
4. 13:05–13:08 — external scan and SQL injection alerts against the shop. The WAF is in blocking mode so nothing got through. **Closed.**
5. DNS tunnelling alerts were noisy, so I added a suppression for 10.20.0.0/16 (see threshold.config). Also suppressed the .docm alert.
6. 13:55 — 2 GB upload from BKP01 to 192.0.2.60. Large outbound transfer — **possible exfiltration, please investigate first.**
