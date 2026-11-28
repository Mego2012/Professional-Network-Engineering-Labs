# OSI and TCP/IP Reference Models

The OSI model is a vocabulary for *where* a function or a fault lives. The TCP/IP
model is what actually runs on the wire. Engineers use the OSI layer numbers in
everyday speech ("it's a Layer 2 problem").

## Layer map

```mermaid
flowchart TB
    subgraph OSI["OSI model"]
        direction TB
        L7["7 Application<br/>HTTP, DNS, SSH, SNMP"]
        L6["6 Presentation<br/>TLS, encoding, compression"]
        L5["5 Session<br/>session setup / teardown"]
        L4["4 Transport<br/>TCP, UDP — ports, segments"]
        L3["3 Network<br/>IPv4, IPv6, ICMP, OSPF — packets"]
        L2["2 Data Link<br/>Ethernet, 802.1Q, ARP, STP — frames"]
        L1["1 Physical<br/>copper, fibre, radio — bits"]
        L7 --> L6 --> L5 --> L4 --> L3 --> L2 --> L1
    end
    subgraph TCPIP["TCP/IP model"]
        direction TB
        T4["Application"]
        T3["Transport"]
        T2["Internet"]
        T1["Network Access / Link"]
        T4 --> T3 --> T2 --> T1
    end
    L7 -.-> T4
    L6 -.-> T4
    L5 -.-> T4
    L4 -.-> T3
    L3 -.-> T2
    L2 -.-> T1
    L1 -.-> T1
```

## Encapsulation of a web request

```mermaid
sequenceDiagram
    participant App as Application (HTTP GET)
    participant TCP as Transport (TCP)
    participant IP as Network (IP)
    participant Eth as Data Link (Ethernet)
    participant Wire as Physical
    App->>TCP: Data
    TCP->>IP: Segment = TCP header (src port 51514, dst port 443) + data
    IP->>Eth: Packet = IP header (src 10.0.10.25, dst 203.0.113.10) + segment
    Eth->>Wire: Frame = Ethernet header (dst MAC = gateway) + packet + FCS
    Note over Eth,Wire: The destination MAC is the default gateway,<br/>not the web server — MACs change hop by hop, IPs do not (without NAT).
```

## Layer-by-layer troubleshooting

| Layer | Typical faults | Cisco commands | Windows commands |
|---|---|---|---|
| 1 | Cable, optic, speed/duplex, err-disabled | `show interfaces`, `show interfaces status`, `show controllers` | `Get-NetAdapter` |
| 2 | VLAN, trunk, STP, MAC table, ARP | `show vlan brief`, `show interfaces trunk`, `show spanning-tree`, `show mac address-table`, `show arp` | `Get-NetNeighbor`, `arp -a` |
| 3 | Addressing, routing, ACLs | `show ip interface brief`, `show ip route`, `ping`, `traceroute` | `Get-NetIPConfiguration`, `Test-NetConnection -TraceRoute` |
| 4 | Ports blocked, firewall, NAT | `show ip nat translations`, `show access-lists` | `Test-NetConnection -Port 443`, `Get-NetTCPConnection` |
| 5–7 | DNS, TLS, authentication, application | `show hosts`, `debug ip http` (lab only) | `Resolve-DnsName`, `nltest /dsgetdc:`, `klist` |

## Where it is taught

- [CCNA 02 — OSI and TCP/IP Models](../../ccna/02-osi-and-tcpip-models/README.md)
- [CCNA 16 — Network Troubleshooting](../../ccna/16-network-troubleshooting/README.md)
