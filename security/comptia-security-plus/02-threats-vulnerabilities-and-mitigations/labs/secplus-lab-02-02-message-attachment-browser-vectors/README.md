# Lab 02-02 — Message, Image, Attachment, Browser and Human-Based Threat Vectors

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-02-02-message-attachment-browser-vectors` |
| Track / Module | Security — CompTIA Security+ — [02 Threats, Vulnerabilities, and Mitigations](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 90 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation |
| Requirements | Ubuntu 24.04 + Python 3 (free); optional oletools, pdfid, zbar-tools (free) |
| Exam mapping | CompTIA Security+ SY0-801 — 2.3.b, 2.3.c, 2.3.d, 2.3.e, 2.3.k |
| Validation status | Static review — both scripts were **run here** (Python 3.13); section 10 is real output. oletools/pdfid/zbarimg steps were not run |

> **Safety and ethics.** Every artefact is synthetic and inert: the "macro" is a text placeholder, scripts only show
> or copy the string `LAB-ONLY-DO-NOT-RUN`, and every link uses reserved `example.*` domains. Still work on an
> isolated VM, never open the files in a mail client or Office, and never send them to real people — this lab is
> about recognising lures, not running phishing.

## 1. Objective

- Name the Security+ **threat vector** of a lure: message-based (email, SMS, RCS, instant messaging, collaboration
  tools), image-based (QR codes, embedded content, CAPTCHA), attachment-based (embedded macros, RTF, PDF),
  browser-based (extensions, JavaScript, password managers, cookies, session tokens) or human-based (impersonation,
  contractor, visitor, biometric, watering hole).
- Find the **static red flags** of each artefact without opening it: header authentication results, mismatched
  domains, tracking pixels, active PDF keys, RTF objects, `vbaProject.bin`, risky extension permissions, cookie flags.
- Explain why some vectors bypass email controls (QR codes, SMS/RCS, collaboration guests, fake CAPTCHAs that make
  the *user* run the command).

**Success criteria:** your vector table classifies all 13 artefacts correctly (answer in section 12), lists at least
two red flags for each suspicious one, and names one control per vector; `report.docx` is correctly called clean.

## 2. Scenario

The help desk at `corp.example.com` forwards a week of "weird stuff": an invoice email, screenshots of texts and chat
messages, a QR sticker found on the lobby Wi-Fi poster, an odd "verify you are human" page, several attachments, a
browser extension a user installed, a cookie export from a web app, a proxy log and the badge system export. You must
say what each item is, how it would reach a victim, and what control would stop it.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| ANALYSIS | Builds and scans the artefacts | Ubuntu 24.04, Python 3.10+, optional `pipx install oletools`, `apt install zbar-tools qrencode` | Yes | 1 |
| SW1 | Host-only network with no route to the Internet | Hypervisor host-only network | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph ISO["Host-only segment 10.2.10.0/24 (no Internet)"]
        A["ANALYSIS 10.2.10.60<br/>build_artefacts.py<br/>scan_artefacts.py"] --- SW1(("SW1"))
    end
    V1["Message-based"] -.-> A
    V2["Image-based"] -.-> A
    V3["Attachment-based"] -.-> A
    V4["Browser-based"] -.-> A
    V5["Human-based"] -.-> A
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ANALYSIS | eth0 | 10.2.10.60/24 | No default gateway (isolated) |
| — | — | 198.51.100.77 | Sending mail server in the lure (RFC 5737) |

## 6. VLAN Table

Not applicable — single isolated host-only segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/build_artefacts.py](scripts/build_artefacts.py) | Writes the 13 inert artefacts to `./artefacts/` |
| [scripts/scan_artefacts.py](scripts/scan_artefacts.py) | Static scanner: vector + red flags per file; never executes content |

## 8. Implementation Steps

1. **Isolate the VM.** Attach ANALYSIS to a host-only network, remove the default gateway (`ip route`), and disable
   shared clipboard/drag-and-drop in the hypervisor.
2. **Build the pack.** `mkdir ~/lab0202 && cd ~/lab0202 && python3 /path/to/scripts/build_artefacts.py`, then
   `ls -l artefacts/`. Before scanning, guess the vector of each file from its name only and write the guess down.
3. **Email (message-based).** `sed -n '1,9p' artefacts/invoice-0412.eml`. Read `Authentication-Results`
   (SPF fail, no DKIM, DMARC fail), compare `Return-Path`, `From` and `Reply-To` domains (look-alike `examp1e`), and
   find the 1×1 remote image (embedded content that confirms the address is live when images load).
4. **Other message channels.** `python3 -m json.tool artefacts/messages.json`. Identify smishing (SMS), an RCS
   "verified business" impersonation, gift-card fraud over instant messaging, and a guest account in a collaboration
   tool pushing an "update". Note which of these your email gateway would never see.
5. **Image-based.** The lobby QR code decodes to `qr-payload.txt` (to practise decoding, run
   `qrencode -o qr.png "$(cat artefacts/qr-payload.txt)"` and `zbarimg qr.png`). Then read `logo.svg` (script inside
   an image) and `verify-human.html` (a fake CAPTCHA that silently copies a command and asks the user to paste it
   into Win+R). Do **not** open the HTML in a browser.
6. **Attachments.** With the optional tools: `rtfobj artefacts/contract.rtf`, `pdfid.py artefacts/statement.pdf`,
   `olevba artefacts/budget.docm` (olevba will report that the placeholder is not a valid VBA project — that is
   expected; the presence of `vbaProject.bin` and the macro-enabled content type is the indicator). Without the tools,
   use `grep -a` for `\objdata`, `/OpenAction`, `/JavaScript` and `unzip -l budget.docm`.
7. **Browser-based.** Read `extension-manifest.json` — what can an extension with `<all_urls>` + `cookies` +
   `webRequest` + `scripting` do to every site, including the password manager's autofill and session cookies?
   Read `cookies.txt` — which session cookie could JavaScript read (no HttpOnly) or travel over HTTP (no Secure)?
8. **Human-based.** Read `proxy.log` (three staff load the same new script host via an industry news site — a
   **watering hole**) and `physical-access.csv` (visitor badge used without escort, contractor badge after contract
   end, biometric reader fallback PIN one minute later — possible **impersonation** of an authorised person).
9. **Run the scanner and compare.** `python3 /path/to/scripts/scan_artefacts.py artefacts/`. Compare with your guesses
   and complete the table in section 12 with one control per vector.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Pack complete | `ls artefacts \| wc -l` | 13 |
| Scanner coverage | `python3 scan_artefacts.py artefacts/ \| grep -c SUSPICIOUS` | 12 (only `report.docx` is clean) |
| Header analysis | `grep Authentication-Results artefacts/invoice-0412.eml` | `spf=fail`, `dkim=none`, `dmarc=fail` |
| Macro indicator | `unzip -l artefacts/budget.docm` | lists `word/vbaProject.bin` |
| Clean control file | scanner line for `report.docx` | `no static red flags` |

## 10. Expected Output

Real output from this repository's run:

```text
built 13 artefacts in artefacts/
budget.docm              attachment-based: Office document
  -> SUSPICIOUS
     - vbaProject.bin present (embedded macros)
     - macro-enabled content type
contract.rtf             attachment-based: RTF
  -> SUSPICIOUS
     - \object
     - \objdata
     - \objupdate
     - \objemb
cookies.txt              browser-based: cookies / session tokens
  -> SUSPICIOUS
     - session cookie SESSIONID@app.corp.example.com missing Secure, HttpOnly, SameSite (session-token theft risk)
extension-manifest.json  browser-based: extension
  -> SUSPICIOUS
     - risky permission <all_urls>
     - risky permission clipboardRead
     - risky permission cookies
     - risky permission scripting
     - risky permission webRequest
invoice-0412.eml         message-based: email
  -> SUSPICIOUS
     - spf=fail
     - dkim=none
     - dmarc=fail
     - reply-to domain freemail.example.org != from domain example-payments.example.com
     - remote 1x1 image (tracking pixel, embedded content)
     - link text 'View invoice on SharePoint' -> host login-microsoft.example.net
     - urgency / pressure language
logo.svg                 image-based: embedded content (SVG)
  -> SUSPICIOUS
     - <script> inside image
messages.json            message-based: SMS / RCS / IM / collaboration
  -> SUSPICIOUS
     - sms: 'Parcel held. Pay 1.99 fee: https://parcel-fee...' from +1-555-0100
     - rcs: 'Card locked, call 555-0199 now...' from Verified Bank (unverified sender)
     - im: 'In a meeting, buy 5 gift cards, send codes...' from ceo.personal@chat.example.org
     - collaboration: 'Teams update required: open https://teams-upd...' from External: it-helpdesk (guest)
physical-access.csv      human-based: visitor / contractor / biometric
  -> SUSPICIOUS
     - V-0042 visitor badge (escort ended 10:00): any later use is unescorted
     - V-0042 visitor tried SERVER-ROOM at 2026-12-14T12:15
     - C-0310 contractor badge used after contract ended 2026-11-30 at 2026-12-14T21:30
     - biometric reader on SERVER-ROOM accepted fallback PIN used at 2026-12-14T21:31 (one minute after contractor entry)
proxy.log                human-based: watering hole
  -> SUSPICIOUS
     - industry-news.example.org loads https://cdn-stats.example.net/s.js for users ['anna', 'li', 'omar']
qr-payload.txt           image-based: QR code
  -> SUSPICIOUS
     - decoded URL host wifi-portal.example.net is not corp.example.com
     - QR hides the URL from the user
report.docx              attachment-based: Office document
  -> no static red flags
statement.pdf            attachment-based: PDF
  -> SUSPICIOUS
     - /JavaScript x1
     - /JS x1
     - /OpenAction x1
     - /EmbeddedFile x1
verify-human.html        image-based: CAPTCHA lure / browser-based: JavaScript
  -> SUSPICIOUS
     - page writes to the clipboard
     - asks user to paste into Run dialog (fake CAPTCHA / 'ClickFix' style)
```

## 11. Troubleshooting Scenarios

**Fault 1 — the scanner misses a renamed attachment.** Copy `budget.docm` to `budget.pdf` and rescan. *Symptom:* the
file is classed as "attachment-based: PDF" with no flags. *Root cause:* the scanner (like many naive filters) trusts
the extension. *Fix:* identify by content (`file budget.pdf` reports a Zip archive; the first bytes are `PK`). Real
gateways use true-file-type detection — check that yours does.

**Fault 2 — the email looks clean in the client.** In a mail client the From line shows "Example Payments" and the link
text says SharePoint. *Symptom:* users report it as genuine. *Root cause:* display names and link text are
attacker-controlled; only the headers and the real `href` host are evidence. *Fix:* teach "check the
Authentication-Results and hover the link", and enforce DMARC `p=reject` on your own domains (module 04 covers
SPF/DKIM/DMARC configuration).

**Fault 3 — QR and SMS lures bypass the email gateway.** *Symptom:* gateway logs show nothing although three staff
entered credentials. *Root cause:* the lure arrived by a QR sticker and SMS on personal phones — outside email
inspection. *Fix:* DNS/web filtering that also covers managed mobiles (MDM), phishing-resistant MFA, and awareness
training that includes quishing and smishing.

## 12. Final Solution

| Artefact | Threat vector (Security+ term) | Key red flag | Control |
|---|---|---|---|
| invoice-0412.eml | Message-based: email | SPF/DMARC fail, reply-to mismatch, link host ≠ text | DMARC enforcement, gateway sandbox, link rewriting |
| messages.json | Message-based: SMS, RCS, instant messaging, collaboration tools | Urgency, unverified sender, external guest | Mobile threat defence, block external chat or label guests |
| qr-payload.txt | Image-based: QR code | URL hidden from the user, non-corporate host | DNS filtering on mobiles, training (quishing) |
| logo.svg | Image-based: embedded content | Script inside an image | Strip active content from SVG/HTML at the gateway |
| verify-human.html | Image-based: CAPTCHA (fake) + browser-based: JavaScript | Clipboard write + "Win+R, Ctrl+V" | Block Run dialog / script interpreters for users, EDR, training |
| contract.rtf | Attachment-based: RTF | `\object\objdata` embedded object | Convert/strip RTF objects, Protected View |
| statement.pdf | Attachment-based: PDF | `/OpenAction` → `/JavaScript`, `/EmbeddedFile` | Disable PDF JavaScript, CDR (content disarm) |
| budget.docm | Attachment-based: embedded macros | `vbaProject.bin`, macro-enabled type | Block macros from the Internet (Mark-of-the-Web) by policy |
| report.docx | — (clean control sample) | none | — |
| extension-manifest.json | Browser-based: extension | `<all_urls>`, cookies, webRequest, scripting | Extension allow list by policy |
| cookies.txt | Browser-based: cookies / session tokens | Session cookie without Secure/HttpOnly/SameSite | Secure cookie flags, short session lifetime, token binding |
| proxy.log | Human-based: watering hole | Same new script host for many staff via one site | Web filtering of newly seen domains, browser isolation |
| physical-access.csv | Human-based: visitor, contractor, biometric, impersonation | Badge use after escort/contract end, biometric fallback | Badge expiry automation, escort policy, no PIN fallback on high-security doors |

Password managers are a browser-based vector in two ways: a malicious extension can read autofilled credentials,
and a look-alike page may trick a user into pasting a password the manager refused to autofill (the refusal *is*
the warning).

## 13. Lessons Learned

- Static triage answers "what is it and how would it run" without running it — always the first step.
- Attackers move to channels with weaker inspection: QR codes, SMS/RCS, chat and collaboration guests, fake CAPTCHAs.
- Many vectors need the **user** to act (enable content, paste a command, scan a code); training and technical
  controls must work together.
- Physical and human vectors leave logs too: badge systems and proxies are security data sources.
- > **ملاحظة:** رمز QR وصفحة CAPTCHA المزيفة يخفيان الرابط أو الأمر عن المستخدم، لذلك لا تراهما بوابة البريد غالباً.

## 14. Cleanup and Reset

- `rm -rf ~/lab0202` (removes the artefact pack and any `qr.png`).
- If you installed tools only for this lab: `pipx uninstall oletools`, `sudo apt remove zbar-tools qrencode`.
- Revert the VM to its pre-lab checkpoint and re-enable shared clipboard only if your policy allows it.
