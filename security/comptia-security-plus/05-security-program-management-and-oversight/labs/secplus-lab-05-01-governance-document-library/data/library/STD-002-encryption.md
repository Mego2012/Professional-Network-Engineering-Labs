---
id: STD-002
type: standard
title: Encryption Standard
owner: Security Architect
approver: CISO
version: 2.0
status: approved
effective: 2026-05-15
next_review: 2027-05-15
classification: internal
parent: POL-004
---
# STD-002 Encryption Standard

| Use | Minimum | Reference |
|---|---|---|
| Data in transit (web, APIs, mail relay) | TLS 1.2 with AEAD cipher suites, TLS 1.3 preferred; SSL 3.0, TLS 1.0 and 1.1 disabled | RFC 8446 (TLS 1.3), RFC 8996 (deprecates TLS 1.0/1.1), RFC 9325 (BCP 195) |
| Remote administration | SSH protocol 2 only, key-based authentication | RFC 4253 |
| Data at rest (laptops, servers holding confidential data) | AES-256 full-disk encryption (BitLocker / LUKS2) | Vendor implementation guides |
| Symmetric keys | AES-128 minimum, AES-256 for restricted data | — |
| Asymmetric keys | RSA 3072 or ECC P-256 / Ed25519 minimum | — |
| Hashing for integrity | SHA-256 or stronger; no MD5 or SHA-1 for security purposes | — |
