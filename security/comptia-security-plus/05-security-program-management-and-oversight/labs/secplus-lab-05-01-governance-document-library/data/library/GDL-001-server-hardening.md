---
id: GDL-001
type: guideline
title: Server Hardening Guideline
owner: Security Architect
approver: CISO
version: 1.0
status: approved
effective: 2026-06-15
next_review: 2028-06-15
classification: internal
parent: STD-003
---
# GDL-001 Server Hardening Guideline (recommendations, not mandatory)

- **Benchmarks:** start from a public consensus benchmark for the OS (for example a CIS Benchmark or a
  DISA STIG) and tailor it; record which recommendations you do not adopt and why.
- **Advisories:** subscribe to vendor security advisories and the national CERT feed; review the CISA Known
  Exploited Vulnerabilities catalogue weekly.
- **Implementation guides:** use the vendor's own hardening and deployment guides for products such as the
  web server and database.
- **Reference architecture:** place internet-facing servers in the DMZ pattern of the company reference
  architecture (reverse proxy → application tier → database tier), never directly on the server VLAN.
