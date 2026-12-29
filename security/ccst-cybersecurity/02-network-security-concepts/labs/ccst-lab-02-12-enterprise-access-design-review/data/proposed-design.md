# Proposed secure-access design v0.9 (draft for review)

Author: network team. Status: for security review. Organisation: Corp Example (corp.example.com), 600 staff,
3 sites, 250 remote workers, 40 external contractors, building IoT (cameras, badge readers), guest Wi-Fi.

## A. Remote access

- A1. All remote workers and contractors use the same TLS remote-access VPN profile with **split tunnelling**;
  the pool 10.200.0.0/22 is permitted to the SERVERS zone on any port "to avoid tickets".
- A2. VPN authentication: AD user name and password. MFA is "planned for next year".
- A3. The VPN concentrator's inside interface is placed in the USERS VLAN to simplify routing.
- A4. Branch sites connect with IKEv2 site-to-site tunnels (AES-256-GCM, DH group 19/20), pre-shared keys
  rotated yearly.

## B. Network access control

- B1. Wired ports: 802.1X (EAP-TLS with machine certificates) for company laptops.
- B2. Devices that fail 802.1X fall back to **MAB**; unknown MACs are placed in the USERS VLAN so that new laptops
  "just work".
- B3. Printers and cameras authenticate with MAB into their own VLANs (PRINTERS, IOT).
- B4. Guest Wi-Fi: open SSID with a captive portal; guests use the internal DNS servers.

## C. Firewall

- C1. Migrate the current rule base (see current-rulebase.csv) 1:1 to the new firewall.
- C2. Rules are reviewed when someone complains.

## D. Monitoring

- D1. Firewall logs kept 7 days on the firewall itself.
