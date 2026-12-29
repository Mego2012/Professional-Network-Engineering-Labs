# OSINT packet (fictional, for passive reconnaissance only)

Collected *without touching* the target: public website copy, job adverts, DNS records published by the
lab DNS server and a certificate-transparency-style list. All names and records are invented.

| Source | Finding |
|---|---|
| Job advert "Systems Engineer" | "Experience with Ubuntu, nginx and OpenSSH; our dispatch portal runs on Linux" |
| Press release | New customer portal `portal.corp.example.com` launched in March |
| Certificate list | `portal.corp.example.com`, `dev-portal.corp.example.com`, `vpn.corp.example.com` |
| Lab DNS (zone export provided by the client) | `portal` → 10.0.150.20, `dev-portal` → 10.0.150.21, `vpn` → 10.0.150.1 |
| Social media | Staff photo shows a badge design and a door with a keypad at the loading bay |
