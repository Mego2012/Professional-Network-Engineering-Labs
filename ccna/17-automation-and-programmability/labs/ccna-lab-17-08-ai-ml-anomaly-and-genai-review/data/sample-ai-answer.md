<!-- SYNTHETIC SAMPLE written for Lab 17-08. It imitates the style of a generative-AI answer,
     including deliberate mistakes, so learners can practise reviewing one. It was not produced by any AI service. -->

## Likely causes

1. Physical layer problem on the link to IP-2: damaged cable, bad transceiver or a duplex/speed mismatch.
   CRC errors are counted on frames that arrived with a bad frame check sequence.
2. Electrical interference or an overloaded link causing collisions.
3. The OSPF flap at 09:02 follows the line-protocol flap, so it is a consequence, not the cause.

## Diagnostic commands

```text
show interfaces GigabitEthernet0/1 | include errors|CRC|duplex
show interfaces counters errors
show controllers GigabitEthernet0/1
show logging | include GigabitEthernet0/1
clear counters GigabitEthernet0/1
interface GigabitEthernet0/1
 ip ospf fast-hello enable
 speed 100
```

## Risks and open questions

- `clear counters` resets the error history so you can see whether errors are still increasing.
- Enabling OSPF fast hello will make the adjacency recover faster after the next flap.
- Forcing speed 100 rules out auto-negotiation problems.
