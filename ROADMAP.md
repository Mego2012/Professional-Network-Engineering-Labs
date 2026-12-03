# Roadmap

The academy's development status and planned work. For the learner's study
order, see [LEARNING-PATH.md](LEARNING-PATH.md).

## Status (2026-12-01)

| Area | Status | Notes |
|---|---|---|
| Framework: conventions, schemas, validators, CI | ✅ Complete | Structure, links, secrets, config lint, YAML/JSON, ruff, pytest, PSScriptAnalyzer, Pester, Ansible syntax, ShellCheck |
| CCNA 200-301 v1.1 | ✅ 17 modules, 20 labs | Static review only |
| CCNP ENCOR 350-401 v1.2 | ✅ 20 modules, 20 labs | Controller-based labs (SD-WAN/SD-Access) need dCloud/DevNet or licensed images for the full experience |
| CCNP ENARSI 300-410 v1.1 | ✅ 10 modules, 10 labs | Includes a 10-fault capstone |
| Windows Server (MCSA legacy + AZ-802 modern) | ✅ 22 modules, 22 labs, script library | Scripts parsed/analyzed in CI; not executed on Windows |
| Veeam Backup & Replication | ✅ 6 modules, 6 labs, 6 tickets | VBR v13 / VMCE+; key cmdlets checked against the Veeam PowerShell reference |
| Kaspersky Security Center | ✅ 6 modules, 6 labs, 5 tickets | KSC 15.1 / Linux 16.x; core ports checked against the official port table |
| Enterprise projects | ✅ 10 projects | |
| Troubleshooting engine | ✅ 39 tickets | Network, Windows, integrated, Veeam, Kaspersky |
| Automation | ✅ 11 projects, offline test suites | |
| Architecture diagrams | ✅ 9 Mermaid references | |
| CML automation | ✅ `tools/cml_lab.py` | All 94 labs/projects export (standard + free profiles); 57 fit CML-Free; not yet imported into a real CML |
| GNS3 dashboard | ✅ `tools/gns3_launcher.py` | Shows which labs run on the devices installed on your GNS3, runs/stops/configures them; IOU/IOL fallback verified port-by-port on a real GNS3 server |
| GNS3 automation | ✅ `tools/gns3_lab.py` | All 94 labs/projects map; 57 of the original 82 built on a real GNS3 2.2.61 server; config push tested against a simulated IOS console |

## Next milestones

### v1.1: Emulator validation

- [ ] Run every CCNA lab in GNS3/CML and switch `validation_status` to `emulator-tested` with `tested_on`.
- [ ] Capture real outputs for the *Expected Output* sections.
- [ ] Run the ENCOR/ENARSI labs on IOSv 15.9 / Cat8000v 17.x and record image-specific differences.
- [ ] Execute the Windows lab scripts on Windows Server 2022 and 2025 evaluation VMs.

### v1.2: CCNA v2.0 alignment (exam live 2027-02-03)

- [ ] Map every module to the official v2.0 exam topics once they are final.
- [ ] Expand hands-on Ansible and AI/automation topics that v2.0 emphasizes.
- [ ] Keep v1.1 mappings until the v1.1 exam retires.

### v1.3: AZ-802 alignment

- [ ] Map the Windows modules to the AZ-802 skills outline once generally available.
- [ ] Add hybrid labs: Azure Arc, Azure Update Manager, Microsoft Entra Connect sync.

### v1.4: Tooling

- [x] `tools/gns3_lab.py`: build any lab in GNS3 from `lab.yaml` via the REST API and push configs over the console (all 94 labs and projects map).
- [x] `tools/cml_lab.py`: export/import every lab to CML with day-0 configs, including a CML-Free (IOL) profile.
- [ ] Verify the CML-Free node definition IDs and IOL command compatibility on a real CML 2.8+ server.
- [ ] Containerlab definitions for labs that run on open-source NOS images.
- [ ] Weekly external-link check job.

### Content backlog

- [ ] A second lab for every module (currently only CCNA 07, 08 and 10 have two).
- [ ] IPv6-only variants of the CCNA routing labs.
- [ ] More integrated Cisco + Microsoft tickets (PKI/EAP-TLS, NTP hierarchy, syslog collector).
- [ ] Full Arabic translations of the lab READMEs (currently summaries only).

## Known limitations

- No lab has been executed on an emulator yet. Every artifact is `static-review`, and expected outputs are representative.
- Proprietary project files (`.pkt`, `.gns3`, `.unl`) are deliberately not shipped (see [docs/lab-platforms](docs/lab-platforms/README.md)).
- Exam blueprints change. Each mapping records the date it was checked (2026-11-28).
