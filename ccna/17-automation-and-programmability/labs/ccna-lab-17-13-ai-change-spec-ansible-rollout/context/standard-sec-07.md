# SEC-07 Remote management access standard (excerpt)

1. VTY access is allowed only from the NOC subnet 10.0.99.0/24 and from the jump host 10.0.98.10.
2. Every other source is denied and logged.
3. SSH only; Telnet is forbidden.
4. Idle sessions end after 10 minutes.
5. Changes are rolled out to one canary router first; the rest follow only if the canary verifies.
