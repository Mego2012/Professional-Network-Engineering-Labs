# Interface Status Report

Critical: 2 | Warning: 1 | Info: 3

| Severity | Device | Interface | State | Description / IP | Next step |
|---|---|---|---|---|---|
| CRITICAL | HQ-ASW1 | Gi0/2 | err-disabled | USER PC-102 | check 'show interfaces status err-disabled' for the cause, fix it, then shut/no shut |
| CRITICAL | HQ-R1 | GigabitEthernet4 | up/down | 10.255.0.1 | Layer 1 up, line protocol down: keepalive/encapsulation/err-disable/far end |
| WARNING | HQ-ASW1 | Gi0/3 | notconnect | PRINTER 2F | described port has no link (cable/endpoint?) |
| INFO | HQ-ASW1 | Gi1/1 | disabled | UNUSED | administratively shut down |
| INFO | HQ-ASW1 | Gi1/3 | disabled | UNUSED | administratively shut down |
| INFO | HQ-R1 | GigabitEthernet5 | admin down | 10.255.0.5 | addressed interface is shut down |
