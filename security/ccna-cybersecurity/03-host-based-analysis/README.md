# Module 03 — Host-Based Analysis

**Scope:** Exam — Cisco CCNA Cybersecurity, exam 200-201 CCNACBR v1.2, domain 3.0 Host-Based Analysis.

Module 02 looked at the wire; this module looks at the **endpoint**. You learn what host intrusion detection, antimalware
and host firewalls decide on and what they log; find your way around Windows and Linux components an attacker touches;
attribute an event to assets, accounts and (carefully) actors; separate indicators of compromise from indicators of
attack; keep chain of custody; classify evidence as best, corroborative or indirect; read OS, SIEM, SOAR, application and
command-line logs; and interpret a sandbox report — hashes, URLs, and systems, events and networking — without trusting
its verdict blindly.

If processes, services and basic logs are new to you, start with
[CCST Cybersecurity module 03 — Endpoint Security](../../ccst-cybersecurity/03-endpoint-security/README.md).

## Learning Objectives

After this module you can:

- Describe how **host-based intrusion detection**, **antimalware/antivirus** and **host-based firewalls** monitor with
  rules, signatures and predictive (machine-learning) models, and what each one logs (3.1.a–c).
- Identify Windows and Linux **operating-system components** in a scenario: processes and their parents, services and
  daemons, registry and configuration files, scheduled tasks and cron, users and groups, file-system permissions,
  logs and `/proc` (3.2).
- Explain the role of **attribution**: assets, threat actor, indicators of compromise, indicators of attack and chain of
  custody (3.3.a–e).
- Classify evidence in given logs as **best**, **corroborative** or **indirect** (3.4.a–c).
- Interpret **OS, SIEM, SOAR, application and command-line logs** to identify an event (3.5).
- Interpret the output of a **detonation chamber / sandbox**: hashes, URLs, and the systems, events and networking
  sections (3.6 with sub-items 3.7.a–c, numbered as Cisco publishes them).

## Exam Mapping

| Exam topic | Where in this module | Labs |
|---|---|---|
| 3.1.a Host-based intrusion detection | [3.1](#31-endpoint-technologies) | 03-01, 03-06, 03-11 |
| 3.1.b Antimalware and antivirus | [3.1](#31-endpoint-technologies) | 03-01, 03-06, 03-09, 03-11 |
| 3.1.c Host-based firewall | [3.1](#31-endpoint-technologies) | 03-01, 03-06, 03-11 |
| 3.2 Operating-system components | [3.2](#32-operating-system-components) | 03-02, 03-07, 03-10, 03-11 |
| 3.3.a Assets | [3.3](#33-attribution) | 03-04, 03-08, 03-10 |
| 3.3.b Threat actor | [3.3](#33-attribution) | 03-04, 03-08, 03-10 |
| 3.3.c Indicators of compromise | [3.3](#33-attribution) | 03-04, 03-07, 03-08, 03-09, 03-10 |
| 3.3.d Indicators of attack | [3.3](#33-attribution) | 03-04, 03-07, 03-08, 03-09, 03-10 |
| 3.3.e Chain of custody | [3.3](#33-attribution) | 03-04, 03-08, 03-10 |
| 3.4.a Best evidence | [3.4](#34-evidence-types) | 03-03, 03-04, 03-07, 03-08, 03-10 |
| 3.4.b Corroborative evidence | [3.4](#34-evidence-types) | 03-03, 03-04, 03-07, 03-08, 03-10 |
| 3.4.c Indirect evidence | [3.4](#34-evidence-types) | 03-03, 03-04, 03-07, 03-08, 03-10 |
| 3.5 OS, SIEM, SOAR, application and command-line logs | [3.5](#35-log-interpretation) | 03-02, 03-03, 03-06, 03-07, 03-08, 03-10, 03-11 |
| 3.7.a Hashes (objective 3.6) | [3.6](#36-malware-analysis-reports) | 03-05, 03-09, 03-10 |
| 3.7.b URLs (objective 3.6) | [3.6](#36-malware-analysis-reports) | 03-05, 03-09, 03-10 |
| 3.7.c Systems, events and networking (objective 3.6) | [3.6](#36-malware-analysis-reports) | 03-05, 03-09, 03-10 |

## Key Concepts

### 3.1 Endpoint technologies

All three technologies sit on the host, so they see what network sensors cannot: the process, the user, the file and
the decrypted content. They differ in **what they decide on**.

| Technology | Decides on | Detection methods | Typical log content |
|---|---|---|---|
| **HIDS** (e.g. Wazuh/OSSEC agent, auditd + rules) | Host events: log lines, file changes, registry, process starts | Rules on log fields, file-integrity baselines (hash, permissions, owner), rootkit checks, anomaly scoring | Rule id, level, agent, decoded fields, file path with old/new hash |
| **Antimalware / antivirus** | File and memory **content** and behaviour | Signatures (hashes, byte patterns, YARA-style rules), heuristics/emulation, reputation, **predictive** ML models scoring features of unknown files | Threat name, path, action (quarantined/blocked/allowed), engine and signature version |
| **Host-based firewall** (Windows Defender Firewall, nftables/iptables, firewalld) | Network 5-tuple per host, often per **application** and **profile** | Ordered rules (first match) or zones; default policy | Allow/drop, direction, addresses, ports, rule name, process (if supported) |

Key points:

- **Signatures** are precise and cheap but only know what has been seen; **predictive AI** generalises to new samples
  but produces scores, not certainties — tune thresholds and review false positives.
- An **exclusion** or **audit mode** silently converts a control into a log source or nothing (lab 03-11).
- HIDS is **detective**; antimalware and host firewalls can be **preventive**. EDR products combine all three with
  telemetry and response actions.
- A host firewall complements the network firewall: it also filters **east-west** traffic inside a VLAN and outbound
  connections of a single process.

```mermaid
flowchart LR
    E["Host event"] --> FW{"Host firewall<br/>5-tuple / app"}
    E --> AV{"Antimalware<br/>signature / ML score"}
    E --> H{"HIDS<br/>rules / FIM"}
    FW -->|drop| L1["firewall log"]
    AV -->|quarantine| L2["AV event"]
    H -->|alert| L3["HIDS alert"]
    L1 & L2 & L3 --> SIEM["SIEM"]
```

### 3.2 Operating-system components

| Component | Windows | Linux | Why the analyst cares |
|---|---|---|---|
| Processes | `tasklist`, Task Manager, Sysmon event 1, Security 4688 | `ps -ef`, `/proc/<pid>/` (`exe`, `cmdline`, `status`) | Parent/child chains (Office → script host) and image paths in user-writable folders |
| Services / daemons | Service Control Manager, `sc query`, System 7045 (new service) | systemd units, `systemctl list-units` | Common persistence; `ImagePath`/`ExecStart` pointing at temp folders |
| Configuration store | Registry hives (HKLM, HKCU); Run/RunOnce keys | Files under `/etc`, user dotfiles | Persistence and policy settings |
| Scheduled execution | Task Scheduler (`schtasks`) | cron, systemd timers | Persistence; regular beacons |
| Accounts | SAM / Active Directory, SIDs, `whoami /all` | `/etc/passwd`, `/etc/shadow`, UID/GID, sudoers | Which identity performed the action; service vs interactive accounts |
| Credentials in memory | LSASS process | `ssh-agent`, keyrings | Credential theft targets |
| File-system permissions | NTFS ACLs; `C:\Users\...\AppData\Local\Temp` user-writable | mode bits, SUID/SGID, `/tmp`, `/dev/shm` | Where unprivileged code can be written and run |
| Logs | Event Log (Security, System, Application, Sysmon) | journald, `/var/log/auth.log`, auditd | Evidence (3.4, 3.5) |
| Kernel / drivers | Drivers, kernel callbacks | Kernel modules, `ld.so.preload` | Rootkits and tampering |

### 3.3 Attribution

Attribution answers **who and what was involved**, at the level the evidence supports.

| Element | Meaning | Example |
|---|---|---|
| **Assets** (3.3.a) | Systems, data and accounts affected or used | SHOP02, the `www-data` service account, the customer database |
| **Threat actor** (3.3.b) | The person or group behind the activity, with motivation and capability | "Unknown; opportunistic; source address 198.51.100.77 (possibly a proxy)" |
| **IOC** (3.3.c) | Artefact that shows a compromise **has happened** — reactive, easily changed | File hash, C2 domain/IP, registry value, mutex |
| **IOA** (3.3.d) | Behaviour that shows an attack **is happening**, regardless of tools — proactive, durable | Web server spawning a shell; Office spawning PowerShell; a process named like a kernel thread running from `/tmp` |
| **Chain of custody** (3.3.e) | Documented, unbroken record of who collected, held, transferred and analysed each evidence item, with integrity hashes | Intake register with SHA-256, every transfer signed and timed |

Rules of thumb: attribute to **assets and accounts** routinely; attribute to an **actor** only with multiple independent
lines of evidence and state confidence. Tool names, languages in strings and IP addresses are weak, easily faked
indicators. A broken custody chain does not make evidence false, but it weakens it and must be documented.

```mermaid
flowchart LR
    IOA["IOA: behaviour<br/>(happening now)"] --> D["Detect early"]
    IOC["IOC: artefact<br/>(already happened)"] --> S["Sweep and block"]
    D & S --> A["Attribution:<br/>assets, accounts, actor + confidence"]
    A --> C["Chain of custody<br/>for every item"]
```

### 3.4 Evidence types

| Type | Definition | Host-analysis example |
|---|---|---|
| **Best evidence** (3.4.a) | Original, unaltered evidence — the item itself, or a verified bit-for-bit copy | Disk image or collected file whose hash matches the intake hash |
| **Corroborative evidence** (3.4.b) | Supports another piece of evidence from an independent source | Proxy log showing the same download the endpoint log shows |
| **Indirect (circumstantial) evidence** (3.4.c) | Implies a fact through inference, together with other facts | An admin logged in a few minutes before the incident |

### 3.5 Log interpretation

| Source | What to look at | Example event |
|---|---|---|
| Windows Security | Event ID, account, logon type, source address, process | 4625 failed logon type 3 from one source many times |
| Sysmon | Process create (1) with parent and command line, network connect (3), process access (10) | `winword.exe` → `powershell.exe -enc ...` |
| Linux auth/journal | sshd accept/fail, sudo, PAM | `www-data : user NOT in sudoers` |
| auditd | `syscall`, `uid`/`auid`, `exe`, `EXECVE` arguments, `SOCKADDR` | uid 33 executing `curl` to an external IP |
| Application | Web server access/error logs, database logs | `POST /admin/upload.php` followed by `GET /uploads/x.php?c=id` |
| SIEM | Rule id/level, normalised fields, correlation, MITRE tags | Alert level 12 "Office spawned script interpreter" |
| SOAR | Playbook steps, enrichment results, decision, actions | `decide -> close_low` for a true positive (fault) |
| Command line | Shell history, PowerShell script-block logging (4104) | Encoded commands, download cradles |

Always normalise time to **UTC** first, then correlate on host, account, process and time.

### 3.6 Malware analysis reports

A detonation chamber (sandbox) runs a sample in an instrumented VM and reports what it saw. The exam lists three report
areas under objective 3.6 (published as 3.7.a–c):

| Section | Contents | How to use it |
|---|---|---|
| **Hashes** (3.7.a) | MD5, SHA-1, SHA-256 (and often SSDEEP/imphash) of the sample and dropped files | Confirm the report is about **your** file; sweep endpoints with the same hash type; remember one byte changes the hash |
| **URLs** (3.7.b) | Contacted URLs and domains, usually **defanged** (`hxxp`, `[.]`) | Refang before searching logs; pivot on domain/IP when URLs contain per-victim parameters |
| **Systems, events and networking** (3.7.c) | Environment (OS, duration, network mode), process tree, file and registry changes, DNS/HTTP/TCP | Hunt for the artefacts; check whether the run was long enough — a "clean" verdict after a sleeping sample is inconclusive |

## Configuration Reference

### HIDS and audit rules (Linux)

```text
# auditd: log every execve and outbound connect with a key
-a always,exit -F arch=b64 -S execve -k exec
-a always,exit -F arch=b64 -S connect -k net
-w /etc/cron.d/ -p wa -k persistence
```

### Host firewall (nftables, default deny inbound)

```text
table inet hostfw {
  chain input {
    type filter hook input priority 0; policy drop;
    ct state established,related accept
    iif lo accept
    ip saddr 10.20.99.15 tcp dport 22 accept
    log prefix "HOSTFW DROP " counter
  }
}
```

### Antimalware signatures used in the labs

```text
# ClamAV custom hash database (.hsb): sha256:size:name - wrong size means no match
<sha256>:<size>:LAB.Sample.A
# YARA family rule: use more than one sample and alternatives
rule LAB_Family { strings: $a = "MARKER|v" $b = "split" condition: any of them }
```

### Windows quick checks (PowerShell)

```text
Get-MpComputerStatus | Select-Object RealTimeProtectionEnabled, AntivirusSignatureAge
Get-MpPreference | Select-Object ExclusionPath, AttackSurfaceReductionRules_Actions
Get-NetFirewallProfile | Select-Object Name, DefaultInboundAction, DefaultOutboundAction, LogBlocked
Get-WinEvent -FilterHashtable @{LogName='System'; Id=7045} -MaxEvents 10
```

## Verification Commands

| Purpose | Command |
|---|---|
| Hash a file | `sha256sum FILE` / `Get-FileHash FILE -Algorithm SHA256` |
| Process tree | `ps -ef --forest` / `Get-CimInstance Win32_Process \| Select ProcessId,ParentProcessId,CommandLine` |
| Listening sockets | `ss -tulpn` / `Get-NetTCPConnection -State Listen` |
| Persistence | `systemctl list-unit-files --state=enabled`, `crontab -l -u USER` / `Get-ScheduledTask`, `reg query HKCU\...\Run` |
| auditd search | `ausearch -k exec -i` |
| SIEM alerts (JSON lines) | `jq -r '[.time,.rule_id,.agent.name] \| @tsv' alerts.jsonl` |
| YARA scan | `yara -s rule.yar DIR` |
| Sandbox report | `jq '{t:.target, v:.verdict, net:.network}' report.json` |

## Troubleshooting

| Symptom | Likely cause | Check |
|---|---|---|
| AV never alerts on a known sample | Exclusion covers the path, realtime off, old signatures | Exclusion list, signature age, engine status |
| HIDS rule enabled but silent | Event not collected or not forwarded | Agent config and forwarding list; send a test event |
| Host firewall allows unwanted traffic | Broad rule above the specific one (first match) | Rule order, profile in use |
| Timeline does not make sense | Mixed time zones / clock drift | Normalise to UTC, check log offsets |
| Sweep finds nothing | Wrong hash type, defanged indicators, exact URL matching | Compare like with like; refang; pivot on domain |
| Custody hash mismatch | Copy altered, wrong file hashed, line-ending conversion | Re-hash the original; document |

## Knowledge Check

**Q1.** A file-integrity alert reports a changed SHA-256 for `/etc/ssh/sshd_config`. Which technology produced it, and is
it preventive or detective?

<details><summary>Answer</summary>

A HIDS (file-integrity monitoring). It is detective — the change already happened.

</details>

**Q2.** An unknown executable is blocked with "score 0.97, Trojan:ML". What detection method is that, and what should you
expect from it?

<details><summary>Answer</summary>

Predictive (machine-learning) detection. It catches unseen variants, but it is probabilistic — expect some false
positives and verify by hash reputation, sandboxing and context.

</details>

**Q3.** Your network firewall blocks inbound RDP from the Internet. Why still configure the host firewall?

<details><summary>Answer</summary>

It controls east-west traffic inside the LAN and outbound traffic per application, and still protects the laptop on
untrusted networks.

</details>

**Q4.** Which Windows component holds credentials that attackers dump from memory, and which Sysmon event shows another
process opening it?

<details><summary>Answer</summary>

LSASS; Sysmon event ID 10 (ProcessAccess) with `TargetImage` lsass.exe.

</details>

**Q5.** Classify: (a) the SHA-256 of a malware file, (b) "a web server process starts a shell and then curl".

<details><summary>Answer</summary>

(a) IOC — an artefact of a compromise, trivially changed by the attacker. (b) IOA — a behaviour that indicates an
attack in progress regardless of the tool.

</details>

**Q6.** A collected binary's hash no longer matches the custody register. What does that mean for the case?

<details><summary>Answer</summary>

Integrity cannot be shown for that item until the discrepancy is explained; it is no longer best evidence. Document,
re-verify against the original, and rely on corroborating sources.

</details>

**Q7.** An admin logged in five minutes before malware appeared. Which evidence type is the login record?

<details><summary>Answer</summary>

Indirect (circumstantial) evidence — it implies, it does not prove.

</details>

**Q8.** auditd shows `uid=33 auid=4294967295 exe="/usr/bin/curl"`. What do uid and auid tell you?

<details><summary>Answer</summary>

uid 33 is usually `www-data` (web server account on Debian/Ubuntu); auid 4294967295 (unset) means no interactive login
session started the process — consistent with code executed through the web server.

</details>

**Q9.** A SOAR playbook closed every alert as low. Name two configuration faults that can cause that.

<details><summary>Answer</summary>

Examples: deduplication key merges different hosts; enrichment looks up the wrong field; decision rules in the wrong
order; default action "close"; rule treats every internal source as trusted.

</details>

**Q10.** A sandbox says "clean" after 60 s; the sample calls Sleep(300000). Conclusion?

<details><summary>Answer</summary>

Inconclusive — the sample evaded the run. Re-run longer or with sleep acceleration, and use static analysis.

</details>

**Q11.** A report lists `hxxps://files[.]example/a.bin?id=7731`. How do you search your proxy logs?

<details><summary>Answer</summary>

Refang it and search for the domain `files.example` (and the path `/a.bin`), not the exact URL — the `id` value is per
victim.

</details>

**Q12.** Which report section tells you the persistence mechanism and which the C2?

<details><summary>Answer</summary>

Systems/events (registry, files, services, tasks) for persistence; networking (DNS, HTTP, TCP) for C2.

</details>

## Labs

Lab environment and addressing for every lab: see the
[certification overview](../README.md#lab-environment). Scripts need Python 3.10+; some labs use YARA, ClamAV,
nftables and network namespaces, all free. All samples are inert or the EICAR test string.

| Lab | Level | Objectives | Purpose |
|---|---|---|---|
| [03-01 Endpoint protection technologies](labs/ccnacbr-lab-03-01-endpoint-protection-technologies/README.md) | Fundamentals | 3.1.a–c | FIM and log rules, signatures, YARA, predictive scoring, host firewall |
| [03-02 OS components](labs/ccnacbr-lab-03-02-os-components-windows-linux/README.md) | Fundamentals | 3.2, 3.5 | Processes, services, registry, tasks, cron, users, sockets, `/proc` |
| [03-03 Log interpretation and evidence types](labs/ccnacbr-lab-03-03-log-interpretation-evidence-types/README.md) | Fundamentals | 3.4.a–c, 3.5 | OS, SIEM, SOAR, application and command-line logs; best/corroborative/indirect |
| [03-04 Attribution and chain of custody](labs/ccnacbr-lab-03-04-attribution-chain-of-custody/README.md) | Fundamentals | 3.3.a–e, 3.4.a–c | Assets, actors, IOC vs IOA, evidence intake and integrity |
| [03-05 Sandbox report](labs/ccnacbr-lab-03-05-sandbox-report-hashes-urls/README.md) | Fundamentals | 3.7.a–c | Read hashes, URLs, systems, events and networking |
| [03-06 HIDS, AV and host firewall tuning](labs/ccnacbr-lab-03-06-hids-av-hostfw-tuning/README.md) | Intermediate | 3.1.a–c, 3.5 | Fix rule order, signature, exclusion, YARA and FIM faults (namespace firewall tests) |
| [03-07 Persistence investigation](labs/ccnacbr-lab-03-07-endpoint-persistence-investigation/README.md) | Intermediate | 3.2, 3.3.c–d, 3.4.a–c, 3.5 | Hunt Linux and Windows persistence; fix a blind hunting script |
| [03-08 SIEM and SOAR log interpretation](labs/ccnacbr-lab-03-08-siem-soar-log-interpretation/README.md) | Intermediate | 3.3.a–e, 3.4.a–c, 3.5 | Fix a playbook that auto-closed a compromise |
| [03-09 Malware report IOC pivot](labs/ccnacbr-lab-03-09-malware-report-ioc-pivot/README.md) | Intermediate | 3.1.b, 3.3.c–d, 3.7.a–c | Evasive "clean" verdict, hash/URL sweeps, family YARA rule |
| [03-10 Host incident investigation and attribution](labs/ccnacbr-lab-03-10-host-incident-investigation-attribution/README.md) | Advanced | 3.2, 3.3.a–e, 3.4.a–c, 3.5, 3.7.a–c | UTC timeline, custody check, report hash check, honest attribution |
| [03-11 Endpoint defense in depth](labs/ccnacbr-lab-03-11-endpoint-defense-in-depth/README.md) | Advanced | 3.1.a–c, 3.2, 3.5 | Make six control layers effective without breaking business |

### References

- Cisco 200-201 CCNACBR exam page: <https://www.cisco.com/site/us/en/learn/training-certifications/exams/cbrops.html>
- NIST SP 800-86 — Integrating Forensic Techniques into Incident Response: <https://csrc.nist.gov/pubs/sp/800/86/final>
- NIST SP 800-61 Rev. 3 — Incident Response Recommendations: <https://csrc.nist.gov/pubs/sp/800/61/r3/final>
- NIST SP 800-92 — Guide to Computer Security Log Management: <https://csrc.nist.gov/pubs/sp/800/92/final>
- RFC 3227 — Guidelines for Evidence Collection and Archiving: <https://www.rfc-editor.org/rfc/rfc3227>
- MITRE ATT&CK — Persistence, Defense Evasion, Credential Access: <https://attack.mitre.org/>
- Microsoft Sysmon documentation: <https://learn.microsoft.com/sysinternals/downloads/sysmon>
- Microsoft Defender attack surface reduction rules: <https://learn.microsoft.com/defender-endpoint/attack-surface-reduction-rules-reference>
- Wazuh documentation: <https://documentation.wazuh.com/current/index.html>
- Linux audit (auditd) man pages: <https://man7.org/linux/man-pages/man8/auditd.8.html>
- YARA documentation: <https://yara.readthedocs.io/>
- ClamAV documentation: <https://docs.clamav.net/>

## ملخص بالعربية

تغطي هذه الوحدة المجال الثالث من امتحان CCNA Cybersecurity (200-201) وهو **التحليل المعتمد على المضيف**. نتعرف أولاً
على تقنيات حماية الأجهزة الطرفية: **نظام كشف التسلل على المضيف (HIDS)** الذي يراقب السجلات وسلامة الملفات بالقواعد،
و**مضاد البرمجيات الخبيثة والفيروسات** الذي يعتمد على التواقيع والقواعد والنماذج التنبؤية بالذكاء الاصطناعي، و**الجدار
الناري على المضيف** الذي يطبّق القواعد بالترتيب على كل جهاز. ثم نحدد **مكونات نظام التشغيل** في ويندوز ولينكس: العمليات
وعلاقة الأب بالابن، والخدمات، والسجل (Registry)، والمهام المجدولة وcron، والحسابات، والصلاحيات، وعملية LSASS. وندرس
دور **الإسناد** في التحقيق: **الأصول** المتأثرة، و**الجهة المهددة** مع درجة الثقة، و**مؤشرات الاختراق (IOC)** التي تدل على
أن الاختراق حدث، و**مؤشرات الهجوم (IOA)** التي تدل على سلوك هجومي جارٍ، و**سلسلة الحيازة** التي توثّق كل من جمع الدليل أو
نقله مع بصمة التجزئة. ونصنّف الأدلة إلى **الدليل الأفضل** (الأصل أو نسخة مطابقة)، و**الدليل المعزِّز** من مصدر مستقل،
و**الدليل غير المباشر** الذي يُستنتج منه. ونقرأ سجلات نظام التشغيل وSIEM وSOAR والتطبيقات وسطر الأوامر بعد توحيد
التوقيت إلى UTC. وأخيراً نفسّر تقارير **صندوق الرمل** (Sandbox): التجزئات، وعناوين URL المعطّلة (defanged)، وأقسام
الأنظمة والأحداث والشبكات، ونعرف متى يكون الحكم "نظيف" غير حاسم بسبب التهرب. تتدرج المعامل الإحدى عشرة من الأساسي إلى
المتقدم، وتعمل كلها على بيانات اصطناعية وعينات خاملة أو ملف اختبار EICAR فقط.
