# Configuration Compliance Report

| Device | Passed | Failed | Score |
|---|---|---|---|
| BR1-R1 | 0 | 14 | 0.0% |
| HQ-ASW1 | 11 | 3 | 78.6% |
| HQ-R1 | 14 | 0 | 100.0% |

## Failures

| Device | Rule | Severity | Detail | Remediation |
|---|---|---|---|---|
| BR1-R1 | SEC-005 | critical | found: 'snmp-server community CHANGE_ME_LAB_ONLY RW' | `no snmp-server community <string> RW ; migrate to SNMPv3 authPriv` |
| BR1-R1 | MGMT-001 | high | non-compliant: line vty 0 4 | `line vty 0 15 ; transport input ssh` |
| BR1-R1 | MGMT-003 | high | missing: 'ip ssh version 2' | `ip ssh version 2` |
| BR1-R1 | SEC-002 | high | found: 'enable password' | `no enable password ; enable algorithm-type scrypt secret <secret>` |
| BR1-R1 | SEC-003 | high | no line matches /^enable (algorithm-type \S+ )?secret / | `enable algorithm-type scrypt secret <secret>` |
| BR1-R1 | LOG-001 | medium | no line matches /^logging host \S+/ | `logging host 10.0.99.50` |
| BR1-R1 | MGMT-002 | medium | non-compliant: line vty 0 4 | `line vty 0 15 ; access-class MGMT-ONLY in` |
| BR1-R1 | NTP-001 | medium | no line matches /^ntp server \S+/ | `ntp server 10.0.99.50` |
| BR1-R1 | SEC-001 | medium | missing: 'service password-encryption' | `service password-encryption` |
| BR1-R1 | SEC-004 | medium | found: 'ip http server' | `no ip http server` |
| BR1-R1 | IF-001 | low | non-compliant: interface GigabitEthernet0/1 | `interface <name> ; description <purpose>` |
| BR1-R1 | LOG-002 | low | missing: 'service timestamps log datetime msec' | `service timestamps log datetime msec` |
| BR1-R1 | MGMT-004 | low | non-compliant: line vty 0 4 | `line vty 0 15 ; exec-timeout 10 0` |
| BR1-R1 | SEC-006 | low | found: 'service pad' | `no service pad` |
| HQ-ASW1 | LOG-001 | medium | no line matches /^logging host \S+/ | `logging host 10.0.99.50` |
| HQ-ASW1 | MGMT-002 | medium | non-compliant: line vty 5 15 | `line vty 0 15 ; access-class MGMT-ONLY in` |
| HQ-ASW1 | IF-001 | low | non-compliant: interface GigabitEthernet0/2 | `interface <name> ; description <purpose>` |
