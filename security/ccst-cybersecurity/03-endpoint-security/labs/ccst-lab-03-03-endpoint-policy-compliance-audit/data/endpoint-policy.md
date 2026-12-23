# Example Dental Group — Endpoint Security Standard (lab document)

Version 1.2 · Owner: IT Security · Classification: Internal · Fictional organisation for training.

| ID | Requirement | Check | Regulatory driver (examples) |
|---|---|---|---|
| EP-01 | Anti-malware real-time protection on; signatures no older than 2 days | Defender status / ClamAV freshclam age | PCI DSS Req. 5; HIPAA 164.308(a)(5)(ii)(B) protection from malicious software |
| EP-02 | Host firewall enabled on every profile; inbound default deny | Firewall profile state / ufw status | PCI DSS Req. 1 (network security controls, incl. on computing devices); GDPR Art. 32 |
| EP-03 | Only the built-in Administrator and the group LAB-ITADMINS are local administrators | Local Administrators membership / sudo group | PCI DSS Req. 7 least privilege; HIPAA 164.312(a)(1) access control |
| EP-04 | Laptops: full-disk encryption (BitLocker) with protection on | manage-bde / Get-BitLockerVolume | HIPAA 164.312(a)(2)(iv) encryption (addressable); GDPR Art. 32(1)(a); PCI DSS Req. 3 for stored card data |
| EP-05 | Latest monthly OS security update installed within 30 days of release | Newest hotfix date / apt upgradable security count | PCI DSS Req. 6.3.3 (critical patches within one month); HIPAA risk management |
| EP-06 | Only software on the Approved Software List; no end-of-life software | Software inventory vs approved list | PCI DSS Req. 6 / 12.5.1 inventory of system components |
| EP-07 | Practice data folder backed up daily; last good backup no older than 26 hours; test restore monthly | Newest backup folder date + restore log | HIPAA 164.308(a)(7) contingency plan; GDPR Art. 32(1)(c) restore availability |
| EP-08 | Every device recorded in the asset register (owner, serial, OS, location) | Hardware inventory vs register | PCI DSS 12.5.1; general asset management |
| EP-09 | BYOD phones/tablets used for e-mail or patient data: MDM enrolled, encrypted, passcode >= 6, not jailbroken/rooted, apps only from the company portal or official store, OS within two major versions, check-in within 14 days | BYOD register check | HIPAA device and media controls; GDPR Art. 32 |
| EP-10 | Software is deployed silently from approved sources (winget / MSI / apt), never from personal downloads | Deployment log | Change and configuration management |

Exceptions require a signed risk acceptance by the practice manager (see module 04).
