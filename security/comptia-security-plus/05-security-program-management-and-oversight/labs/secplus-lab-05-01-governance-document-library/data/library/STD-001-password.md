---
id: STD-001
type: standard
title: Password and Authenticator Standard
owner: IAM Lead
approver: IT Helpdesk
version: 1.3
status: approved
effective: 2026-04-15
next_review: 2027-04-15
classification: internal
parent: POL-003
---
# STD-001 Password and Authenticator Standard

| Control | Requirement |
|---|---|
| Length | Password-only accounts: 15 characters minimum; passwords used with MFA: 8 minimum; allow at least 64 |
| Composition | No forced character-class rules; allow spaces and all printable characters |
| Blocklist | Reject passwords found in breached-password and dictionary lists |
| Expiry | No periodic forced change; force change on evidence of compromise |
| Storage | Salted, slow hash (Argon2id, scrypt, bcrypt or PBKDF2 with a high work factor) |
| Lockout / throttling | Throttle after 10 consecutive failures; alert the SOC |
| Privileged accounts | Phishing-resistant MFA (FIDO2 / smart card) |
