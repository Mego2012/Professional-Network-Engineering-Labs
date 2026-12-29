# Answer Key — Lab 02-08

## Faults in `config/broken.json`

With the broken configuration only `01-wire-request.eml` is MALICIOUS, five messages are "suspicious"/"clean" that
should not be, and the physical correlation finds nothing.

| # | Field | Fault | Effect | Fix |
|---|---|---|---|---|
| 1 | `identity_header` | `Return-Path` (envelope sender) | 07 is not recognised as an exact-domain spoof of `corp.example.com`: the envelope domain is `mailer.example.net`, but users see — and DMARC protects — the **From** header | `From` |
| 2 | `allowed_link_domains` | contains `example.net`; suffix matching then trusts every `*.example.net` host | `sso-corp.example.net`, `benefits-portal.example.net` and `corp.example.com.keep-pass.example.net` pass | Allow exact corporate/SaaS domains only |
| 3 | `parse_html_hrefs` | `false` — only link **text** is read | 02 shows the trusted text `https://sso.corp.example.com/review` while the real `href` goes to `sso-corp.example.net` | `true` (always analyse the `href`) |
| 4 | `use_qr_header` | `false` | 03's QR destination (decoded by the gateway into `X-Gateway-QR-Decoded`) is never checked | `true` |
| 5 | `inspect_attachment_content` | `false` — extension check only | `PO-7781.doc` is a ZIP/OOXML with `vbaProject.bin`; the `.doc` name hides it | `true` (true-file-type detection) |
| 6 | `badge_utc_offset_hours` | `0` — badge export is in local time (UTC+3), CCTV is UTC | No correlation; the tailgating is invisible | `3` |

Success: with your fixed file the output equals section 10 of the README (5 MALICIOUS, 1 suspicious, 1 clean,
3 correlated physical events).

## Message verdicts (analyst, not tool)

| Message | Security+ attack | Vector | Final verdict |
|---|---|---|---|
| 01 | Whaling / BEC, impersonation of the CEO | Message-based: email; look-alike domain with valid SPF/DKIM/DMARC **for the look-alike** | Malicious — authentication proves who sent it, not that the sender is who they claim |
| 02 | Spear phishing (names project, manager) | Email; deceptive link (browser-based credential theft) | Malicious |
| 03 | Quishing | Image-based QR inside an attachment-based PDF | Malicious |
| 04 | Phishing with macro document | Attachment-based: embedded macros | Malicious |
| 05 | — | — | Clean (aligned DMARC, allowed link) |
| 06 | Vendor email compromise + pretext for the physical intrusion ("printer technician tomorrow 08:00") | Supply chain / human-based: impersonation, contractor | **Malicious by correlation** — the tool says "suspicious"; the visit happened next morning |
| 07 | Phishing with exact-domain spoof | Email; DMARC fail on own domain | Malicious — and proof that `corp.example.com` should publish `p=reject` |

## Physical sequence (UTC)

04:58 a hi-vis person **tailgates** omar through HQ-MAIN (one badge, two people) · 05:41 the visitor badge V-0099 is
denied at the server room, 30 s later the same person **tailgates** li through it · 06:30 CCTV shows **shoulder
surfing** (photographing whiteboard and monitor). Physical controls that failed: access vestibule (would have
stopped piggybacking), escort rule for visitor passes, staff challenge culture.

## Attribution (2.2 / 2.3.a)

Observed: researched targets (CFO, Falcon project, partner relationship), compromise of a supplier mailbox, combined
email + QR + physical intrusion, interest in diagrams and the server room, a wire-fraud attempt in parallel.
Best fit: **organized crime / crime syndicate** for the BEC branch (financial motivation), but the physical
reconnaissance of the server room and the photographed designs point to **espionage / intellectual property** — a
**well-resourced, sophisticated external** actor; a **competitor** or **state-sponsored** group are the alternative
hypotheses. It is *not yet* an APT: there is no evidence of persistent access — the next step is to check the
server room for rogue devices (lab 02-12 continues the story). An unskilled attacker or hacktivist does not fit
(no publicity, high preparation).
