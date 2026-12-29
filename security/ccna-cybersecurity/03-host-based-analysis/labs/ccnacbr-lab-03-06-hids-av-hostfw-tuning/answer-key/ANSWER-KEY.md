# Answer Key — Lab 03-06

| # | Component | Planted fault (configs/initial) | Measured symptom | Fix (configs/final) |
|---|---|---|---|---|
| F1 | Host firewall | `policy accept` on input | `fw_test.sh`: tcp/3306 open from admin and user | `policy drop` |
| F2 | Host firewall | `tcp dport 22 accept` **before** the admin-only SSH rule — first match wins | SSH open from the user subnet | Delete the broad rule; keep only `ip saddr 10.20.99.0/24 tcp dport 22 accept` |
| F3 | Host firewall | Output rule for 4444 has `log` but no `drop` | lnx1 → admin tcp/4444 open, yet the log prefix says BLOCK | Add `drop`; name log prefixes after the verdict |
| F4 | Host firewall / HIDS | Final input rule only logs (`HOSTFW-DROP`) under policy accept, without rate limit | HIDS alerts on "drops" for traffic that was accepted; log flood possible | Policy drop + `limit rate` on the log rule |
| F5 | Antivirus | `lab.hsb` size field 69 instead of 68 | ClamAV finds nothing, even in Downloads | Correct size (ClamAV matches hash **and** size) |
| F6 | Antivirus | `--exclude-dir=/var/tmp` | Dropped EICAR in `var/tmp/.cache-upd.com` never scanned | Remove the exclusion; attackers favour world-writable folders |
| F7 | YARA | EICAR rule `$e at 0` (string starts at offset 28) | No EICAR match | `$e in (0..68)` |
| F8 | YARA | Downloader rule `filesize < 2KB and all of them`, `Net.WebClient` only | 3 KB HttpClient variant missed | Alternatives grouped (`any of ($dl*) and any of ($ex*)`), realistic size limit |
| F9 | HIDS FIM | Only `etc/ssh` watched | sudoers and cron persistence not reported | Watch `etc/sudoers.d` and `etc/cron.d` (and real-time on a real agent) |

Success: initial run — firewall 7/7 open, AV 0 hits, YARA 0 hits, FIM 1 change; final run — firewall exactly as designed
(22 admin only, 80 both, 3306 none, 4444 out blocked), AV 2 hits, YARA 3 hits, FIM 3 changes.

Predictive/AI note (3.1.b): a behaviour model on a real EDR would likely flag `upd.ps1` without a string rule, but it would
also need tuning; signature and rule faults like F5–F8 are the most common reason a "detected in the lab" sample is missed in production.
