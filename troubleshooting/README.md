# Troubleshooting Engine

Real networks rarely fail in tidy ways. This section holds **tickets**: each one
is a realistic fault that has already been injected, with the evidence you would
see in production and a separate, verified fix.

The full, generated list with symptoms is in
[TROUBLESHOOTING-INDEX.md](../TROUBLESHOOTING-INDEX.md).

| Area | Tickets | Directory |
|---|---|---|
| Network (Cisco IOS) | 17 | [network/](network/) |
| Windows Server / Active Directory | 8 | [windows/](windows/) |
| Integrated Cisco + Microsoft | 3 | [integrated/](integrated/) |
| Backup and recovery (Veeam) | 6 | [veeam/](veeam/) |
| Endpoint security (Kaspersky) | 5 | [kaspersky/](kaspersky/) |

Every lab also contains section *11. Troubleshooting Scenarios* with at least two
faults, and three labs are complete multi-fault exercises:
[CCNA 16-01](../ccna/16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md),
[ENARSI 01-01](../ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-01-ospf-troubleshooting/README.md) and the
[ENARSI 10-01 capstone](../ccnp-enterprise/enarsi/10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md).

## How to work a ticket

```mermaid
flowchart LR
    A["Load broken/<br/>configs or scripts"] --> B["Read Scenario +<br/>Symptoms only"]
    B --> C["Form a hypothesis<br/>(which layer? which device?)"]
    C --> D["Run Diagnostic Commands<br/>collect evidence"]
    D --> E{"Root cause<br/>proven?"}
    E -- no --> C
    E -- yes --> F["Apply the minimal fix"]
    F --> G["Verify: fault gone<br/>AND nothing else broke"]
    G --> H["Compare with fixed/<br/>+ Lessons Learned"]
```

1. **Reproduce.** Load every file from `broken/` (Cisco: paste the configs; Windows: run the `broken/` script with `-WhatIf` first, on a lab VM snapshot).
2. **Read only the Scenario and Symptoms** sections. Cover the rest.
3. **Diagnose** with a method: bottom-up (L1→L7), top-down, follow-the-path, or divide-and-conquer at the layer the symptoms point to.
4. **Write down the root cause** as one sentence naming the exact device and line, *before* you read *Root Cause Analysis*.
5. **Fix minimally**, then **verify**, and diff your result against `fixed/`.

## Ticket anatomy

```text
TS-NET-007-ospf-area-mismatch/
├── README.md     Scenario · Symptoms · Diagnostic Commands · Root Cause Analysis · Correction · Verification · Lessons Learned
├── ticket.yaml   id, domain, difficulty, symptom, root cause, validation status
├── broken/       full configs / scripts that reproduce the fault
└── fixed/        corrected state (network tickets differ from broken/ only by the fault)
```

Format rules: [TROUBLESHOOTING-TEMPLATE.md](../docs/conventions/TROUBLESHOOTING-TEMPLATE.md).

## Diagnostic toolkit

| Layer / area | Cisco | Windows |
|---|---|---|
| Physical / link | `show interfaces`, `show interfaces status err-disabled` | `Get-NetAdapter`, `Get-NetAdapterStatistics` |
| Switching | `show vlan brief`, `show interfaces trunk`, `show spanning-tree`, `show etherchannel summary`, `show mac address-table` | — |
| Routing | `show ip route`, `show ip protocols`, `show ip ospf neighbor`, `show ip eigrp neighbors`, `show ip bgp summary` | `Get-NetRoute`, `Test-NetConnection -TraceRoute` |
| Services | `show ip dhcp binding`, `show ip nat translations`, `show standby brief`, `debug ip dhcp server packet` (lab only) | `Resolve-DnsName`, `Get-DhcpServerInDC`, `ipconfig /all` |
| Security | `show access-lists`, `show authentication sessions`, `show aaa servers` | `Get-NetFirewallProfile`, `Get-NetFirewallRule`, `Get-WinEvent` |
| Directory | — | `dcdiag /v`, `repadmin /showrepl`, `gpresult /h`, `klist`, `setspn -X`, `w32tm /query /status`, `nltest /dsgetdc:` |

## Validation status

All tickets are `static-review`: broken and fixed configs pass the repository's
linters and secret scanner, and the PowerShell scripts are parsed and analysed in
CI. The diagnostic outputs shown are representative, not captured from a live run.
