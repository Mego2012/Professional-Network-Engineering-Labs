# TS-KSC-004 — Repository update download fails after the proxy migration

| Item | Value |
|---|---|
| Domain | Endpoint security (Kaspersky Security Center) |
| Difficulty | Intermediate |
| Systems | KSC01 (KSC 15.1), explicit proxy `proxy.corp.example.com:3128`, perimeter firewall, 148 managed devices |
| Related lab | [ksc-lab-05-01-update-repository-and-patching](../../../kaspersky/05-updates-vulnerabilities-and-patches/labs/ksc-lab-05-01-update-repository-and-patching/README.md) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
flowchart LR
    KSC01["KSC01 10.0.100.20<br/>task: Download updates<br/>to repository"]
    PX["proxy.corp.example.com:3128<br/>explicit, requires authentication"]
    FW["Perimeter firewall<br/>direct 443 from servers: DENY"]
    KL["Kaspersky update servers"]
    KSC01 -- "1) direct 443 (as found)" --x FW
    KSC01 -- "2) via proxy, no credentials -> 407" --x PX
    PX --> KL
```

> **Ticket #KSC-2391 (SOC):** "The KSC dashboard shows 140+ devices with
> outdated anti-malware databases. The repository task fails every hour."

Change log: 2026-11-28, network change NET-0915 replaced the transparent web
gateway with an explicit authenticating proxy and blocked direct Internet
access from the server segment. On 2026-12-01 an administrator entered the
proxy in KSC "to fix updates".

## Symptoms

| Works | Does not work |
|---|---|
| Agents connected to KSC01; policies and tasks delivered | *Download updates to the Administration Server repository*: *Failed* every hour ([broken/update-download-results.log](broken/update-download-results.log)) |
| Laptops on home networks update directly (fallback source) | Office devices: status *Databases outdated* after 3 days |
| Browsing from admin PCs through the proxy with user credentials | Error text changed on 2026-12-01 from *timeout* to *Proxy server authentication required (407)* |

## Diagnostic Commands

1. **Task history** (console → task → *Results*): failures since 2026-11-28 09:00, the time of NET-0915.
2. **Direct path from KSC01:**

```text
PS C:\Lab> .\Test-KscUpdateSourceReachability.ps1
Uri                                Dns            Tcp443Direct Https                          Path
https://dnl-01.geo.kaspersky.com/  198.51.100.80         False ERROR: The operation has timed out direct
WARNING: ...: no direct path on 443. If the network requires a proxy, configure it in KSC ...
```

   DNS works; TCP 443 direct times out → perimeter block confirmed.

3. **Through the proxy without credentials:**

```text
PS C:\Lab> .\Test-KscUpdateSourceReachability.ps1 -ProxyUri http://proxy.corp.example.com:3128
Https: HTTP 407 ProxyAuthenticationRequired
WARNING: ...: proxy requires authentication (407). Set proxy credentials in KSC Internet access settings.
```

4. **KSC configuration:** Administration Server properties → *Internet access settings* ([broken/InternetAccessSettings.json](broken/InternetAccessSettings.json)): proxy set, authentication *none*.
5. **Proxy log** (network team): requests from 10.0.100.20 with status 407, no user name.

## Root Cause Analysis

- The Administration Server downloads updates itself, using the proxy settings
  in its **own** Internet access settings (not the logged-on admin's browser
  proxy). With "no proxy" it tried direct HTTPS, which the perimeter now drops
  → timeouts.
- After the proxy was added without authentication, the proxy answered 407 to
  every request → task still failing with a different error.
- Devices depend on the repository (first update source = KSC); only devices
  outside the office still updated through the fallback source.

## Correction

1. Request a dedicated proxy service account `CORP\svc-ksc-proxy` (no interactive logon, member of `GG-Proxy-ServiceAccounts`) and an allow rule on the proxy for the Kaspersky update/KSN host list published on support.kaspersky.com.
2. KSC01 → Administration Server properties → Internet access settings: proxy `proxy.corp.example.com:3128`, bypass local addresses, **authentication with the service account** (typed in the console; the credential is stored by KSC, not in documentation). Target: [fixed/InternetAccessSettings.json](fixed/InternetAccessSettings.json).
3. If KSN Proxy is used, it follows the same Internet access settings — verify KSN status after the change.
4. Run the download task manually; then let the KES Update tasks (scheduled after repository update) run, or start them for *Databases outdated* devices.

## Verification

- `Test-KscUpdateSourceReachability.ps1 -ProxyUri http://proxy.corp.example.com:3128 -ProxyUseCredential` → `HTTP 200` ([fixed/update-download-results.log](fixed/update-download-results.log)).
- Task results: *Completed*, repository databases dated today.
- Dashboard: *Databases outdated* count back to 0 within the update cycle; spot-check a device's database date.
- Proxy log: requests from 10.0.100.20 authenticated as `svc-ksc-proxy`, status 200.

## Lessons Learned

- Network changes that alter Internet egress (proxy, TLS inspection, firewall) must list server-side consumers such as KSC, WSUS and licensing services.
- Alert on *Download updates* task failures and on the *Databases outdated* count; three days without updates is a security incident in itself.
- Read the error text history: the change from *timeout* to *407* showed exactly what the first fix achieved and what was still missing.
- Keep the out-of-office fallback to Kaspersky servers — it kept part of the fleet protected during the outage.
