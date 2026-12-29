# Rules of engagement — lab reconnaissance and functional test (template)

| Item | Value |
|---|---|
| Client authorisation | Signed by the CISO of Example Logistics (fictional) on <date> |
| Test type | Partially known environment: the client gave IP ranges and the OSINT packet, no credentials |
| In scope | 10.0.150.20 (TARGET01) only |
| Out of scope | 10.0.150.1 (gateway), 10.0.150.21 (dev-portal — not yet approved), anything outside 10.0.150.0/24, denial of service, password guessing beyond the functional test account |
| Allowed | Passive capture, ping sweep, TCP SYN and version scan, one SSH root login attempt (functional test of the baseline) |
| Window | <date> 09:00–12:00 |
| Stop condition | Any service crash or unexpected host → stop and call the client contact |
| Behavioural test | Clean desk walk-through and tailgating observation at the lab office, announced to the facilities manager, no deception beyond observation |
