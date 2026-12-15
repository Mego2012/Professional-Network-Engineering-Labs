# Academy Style Guide and Authoring Conventions

This document is the single source of truth for how content in this repository is
structured. The validators in [`tools/`](../../tools) enforce most of these rules
automatically in CI (see [`.github/workflows/validate.yml`](../../.github/workflows/validate.yml)).

## 1. Language

- Technical text, commands, configuration and code: **English**.
- Every module README ends with a section `## ملخص بالعربية` (Arabic summary) that
  explains the key ideas in clear Modern Standard Arabic. Keep CLI commands and
  protocol names in English inside the Arabic text.
- Labs and tickets may add short Arabic notes (`> **ملاحظة:** ...`) where a concept
  is commonly misunderstood.

## 2. Repository layout

```text
ccna/<NN-module>/README.md                 # module theory + reference
ccna/<NN-module>/labs/<lab-id>/            # one directory per lab
ccnp-enterprise/encor/<NN-module>/...       # same structure
ccnp-enterprise/enarsi/<NN-module>/...
windows-server/<NN-domain>/<NN-module>/...  # same structure, PowerShell instead of IOS
windows-server/scripts/                     # reusable PowerShell tooling
projects/<NN-project>/                      # integrated enterprise projects
troubleshooting/<domain>/<ticket-id>/       # troubleshooting engine tickets
automation/<NN-project>/                    # Python / Ansible / CI projects
docs/                                       # architecture, platforms, conventions
tools/                                      # repository validators and generators
```

Directory names: lowercase, words separated by `-`, numeric prefix for ordering
(`06-vlans-and-trunking`). No spaces. No empty directories.

## 3. Module README (required headings)

Every module `README.md` must contain these level-2 headings (validator:
`tools/validate_structure.py`):

| Heading | Content |
|---|---|
| `## Learning Objectives` | Measurable outcomes ("Configure…", "Explain…", "Troubleshoot…") |
| `## Exam Mapping` | Blueprint objective numbers, or "Supplementary — not on current exam" |
| `## Key Concepts` | The detailed explanation. Use sub-headings, tables, Mermaid diagrams |
| `## Configuration Reference` | Annotated CLI / PowerShell examples |
| `## Verification Commands` | Commands + what to look for in the output |
| `## Troubleshooting` | Common faults, symptoms, diagnostic flow |
| `## Knowledge Check` | 8+ questions; answers inside `<details>` blocks |
| `## Labs` | Links to the module's labs |
| `## ملخص بالعربية` | Arabic summary |

## 4. Lab directory

```text
<lab-id>/
├── README.md            # 13 mandatory sections (see LAB-TEMPLATE.md)
├── lab.yaml             # machine-readable metadata + topology (schema below)
└── configs/
    ├── initial/         # optional: starting configs (may contain deliberate faults)
    └── final/           # mandatory for network labs: full solution configs, <HOSTNAME>.cfg
```

Windows Server labs use `scripts/` (PowerShell) instead of, or in addition to,
`configs/`. Lab ids: `<track>-lab-<module>-<seq>-<slug>`, e.g.
`ccna-lab-06-01-vlans-trunking`, `encor-lab-05-01-ebgp-basics`,
`win-lab-02-01-first-domain-controller`.

See [LAB-TEMPLATE.md](LAB-TEMPLATE.md) for the exact README headings and
[lab-schema.json](lab-schema.json) for `lab.yaml`.

## 5. Cisco configuration files (`*.cfg`)

- One file per device, named exactly after the device hostname: `R1.cfg`, `DSW1.cfg`.
- Must contain `hostname <NAME>` matching the file name and end with a line `end`.
- Written in `show running-config` style so it can be pasted into global
  configuration mode (start from `!`/`hostname`, no `configure terminal`).
- Use interface names that match the image named in `lab.yaml`
  (IOSv: `GigabitEthernet0/0`; IOSvL2: `GigabitEthernet0/0`…`3/3`;
  CSR1000v/Cat8000v: `GigabitEthernet1`; Packet Tracer 2960: `FastEthernet0/1`).
- No tabs. Comments use `!`.

## 6. Credentials and secrets policy (MANDATORY)

- Never commit a real password, key, token, community string or certificate key.
- Cisco configs use the literal placeholder **`CHANGE_ME_LAB_ONLY`** wherever a
  secret is syntactically required:
  ```text
  enable algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
  username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
  snmp-server community CHANGE_ME_LAB_ONLY RO 10
  crypto isakmp key CHANGE_ME_LAB_ONLY address 203.0.113.2
  ```
- PowerShell: obtain secrets with `Get-Credential` or `Read-Host -AsSecureString`.
  Never use `ConvertTo-SecureString "literal" -AsPlainText`.
- Python / Ansible: read secrets from environment variables, `getpass`, or Ansible
  Vault. Example inventories contain no secrets.
- `tools/check_secrets.py` fails CI if any of this is violated.

## 7. Addressing

Follow [ADDRESSING-STANDARD.md](ADDRESSING-STANDARD.md): RFC 1918 for internal
networks, RFC 5737 (`192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24`) for
simulated public/ISP space, RFC 3849 (`2001:db8::/32`) for IPv6, private ASNs
(64512–65534) for BGP. Never use real public addresses or real ASNs.

## 8. Honesty about validation

Every lab `lab.yaml` declares `validation_status`:

- `static-review` — configurations were written and statically checked
  (syntax conventions, consistency of addressing/hostnames) but **not executed**
  on an emulator.
- `emulator-tested` — only after a contributor actually ran the lab in GNS3,
  EVE-NG, CML, Packet Tracer or real hardware, recording platform and image
  version in `tested_on`.

Expected-output sections show **representative** output based on documented IOS
behaviour; values such as timers, uptime and MAC addresses will differ.

## 9. Diagrams

Use Mermaid (`flowchart`, `graph`, `sequenceDiagram`) inside Markdown so diagrams
render on GitHub and stay version-controlled. Label links with interface names
and subnets. Avoid images unless absolutely necessary.

## 10. Knowledge checks

Format:

```markdown
**Q1.** Which STP port state forwards frames and learns MAC addresses?

<details><summary>Answer</summary>

Forwarding. ...short explanation...

</details>
```

## 11. Certification scope labels

Use one of these badges at the top of CCNP and Windows content:

- `**Scope:** Exam — <exam code and version>`
- `**Scope:** Supplementary — beyond the current exam blueprint`
- `**Scope:** Legacy — historical MCSA (70-740/741/742) content, retired 2021`

<a id="lab-rule"></a>

## 12. The 3-lab rule (permanent)

**Every topic has at least three practical labs.** A topic is a module directory, i.e. any directory
that contains `labs/` (CCNA, CCNP, Windows Server, Veeam, Kaspersky, Firewalls, Lab Platforms, Automation topics, …).
`tools/validate_structure.py` enforces the rule in CI, so a new topic with fewer than three labs fails the build.

| Lab | `level` in lab.yaml | Purpose |
|---|---|---|
| 1 | `fundamentals` | Core implementation of the topic from a clean start |
| 2 | `intermediate` | Real-world configuration: more devices, integration with other services, operational tasks |
| 3 | `advanced` | Enterprise-scale design, failure handling, or a multi-fault troubleshooting scenario |

`level` is relative to the topic: lab 1 of an advanced CCNP topic can still have `difficulty: advanced`,
because `difficulty` compares labs across the whole curriculum.

The three labs must teach **different skills**. They are not variations of the same exercise.
Adapt the progression to the subject. Veeam labs, for example, cover backup → recovery → troubleshooting/DR,
and Kaspersky labs cover deployment → security management → incident/troubleshooting workflows.

Every lab also:

- has the 14 numbered sections of [LAB-TEMPLATE.md](LAB-TEMPLATE.md), including **14. Cleanup and Reset**;
- lists every external image, product and licence in `requirements` (lab.yaml) and in section 3, saying whether a
  free/evaluation option exists. Whether a lab fits CML-Free is computed automatically and shown in `LAB-INDEX.md`;
- builds with `tools/gns3_lab.py` and exports with `tools/cml_lab.py`. CI runs `plan --all` for both.

`tools/lab-rule-pending.txt` lists modules written before the rule. They produce warnings until they are upgraded.
Never add a new module to that file.

## 13. Question banks

Question banks live in `questions/<certification-id>/<topic-id>.yaml` and follow
[question-schema.json](question-schema.json). `tools/questions.py` enforces these rules in CI:

- **Original only.** Never reproduce, paraphrase or reconstruct real exam questions, dumps or copyrighted course material.
- **At least 20 questions per topic**, at least 100 per official domain, and 3 fixed mock forms per certification.
- **Every choice explains itself:** why it is right, or exactly why it is wrong.
- **No answer-length cue.** In a topic file, the correct choice may be the unique longest option in at most 40% of
  single-answer questions. Make distractors as specific as the answer instead of padding text.
- **Official values only when published.** Exam duration, question count and passing score are marked `official`
  only with a vendor source; otherwise they are `project` values and the simulator says so.
