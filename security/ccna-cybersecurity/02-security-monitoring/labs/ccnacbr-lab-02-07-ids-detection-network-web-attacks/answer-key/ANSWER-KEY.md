# Answer Key — Lab 02-07 broken.rules

Run against `attacks.pcap` with `HOME_NET=[10.20.0.0/16]`, `broken.rules` produces only 9002001, 9002002 and
9002008 (×2). Fixes, with the reason each rule missed:

| SID | Fault | Why it misses | Fix |
|---|---|---|---|
| 9002003 | `content:"union"; content:"select"` without `nocase` | Content matching is case-sensitive; the payload is `UNION SELECT` | Add `nocase;` to both contents |
| 9002004 | Unescaped `;` inside the `pcre` value | Suricata stops parsing the option at `;` — the rule is **not loaded** (`E: detect-parse: bad option value formatting`) | Write the semicolon as `\x3b` (or escape it as `\;`); always read the engine's start-up errors |
| 9002005 | `http.uri.raw` | The raw URI still contains `%3Cscript%3E`; only `http.uri` is normalised (percent-decoded) | Use `http.uri` (or match the encoded form as well) |
| 9002006 | `track by_src, count 2000, seconds 2` | 400 SYNs in 1 s never reach 2000; tracking by source also misses a spoofed (many-source) flood | `track by_dst, count 200, seconds 2` |
| 9002007 | `udp any any -> $HOME_NET 53` | Watches queries **to** port 53; the amplification traffic is responses **from** port 53 to the victim | `udp any 53 -> $HOME_NET any` |
| (run) | `HOME_NET=[10.30.0.0/16]` (Task 6 fault) | No rule matches because every rule's destination is `$HOME_NET` — 0 alerts and no error | Set HOME_NET to the protected ranges; check with `suricata --dump-config | grep HOME_NET` |

The HTTPS session to port 443 produces **no** web alert with any rule: the SQL injection inside it is encrypted
(2.3.e). Detection needs TLS termination at a reverse proxy/WAF, endpoint/web-server logs, or TLS inspection.

Success criteria: after the fixes, `fast.log` contains exactly one alert each for 9002001–9002007 and two for 9002008
(nine lines), and no alert has a source other than 10.20.10.66 or 10.20.100.53.
