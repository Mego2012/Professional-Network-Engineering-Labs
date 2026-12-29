# Rules of engagement — test of the MDR agent integration (draft for vendor approval)

| Item | Agreement |
|---|---|
| Parties and authorisation | Example Logistics (client), Alder MDR (provider, owner of the cloud console), internal red team (tester). Written approval from both the CISO and the provider's security officer before any test |
| Objective | Confirm that tampering with the endpoint agent on lab machines is detected and escalated within the SLA |
| In scope | Three lab laptops (10.0.105.31–33) enrolled in a separate test tenant of the provider |
| Out of scope | Production endpoints, the provider's own infrastructure and console, other customers, social engineering of provider staff, denial of service |
| Techniques allowed | Attempt to stop or uninstall the agent with local admin rights; benign simulated malware (EICAR test file only) |
| Window | 2027-02-10 09:00–17:00 local time; provider SOC informed of the window but not the exact times |
| Communication | Named contacts with phone numbers on both sides; code word "STOP-STOP" halts the test immediately |
| Data handling | No real customer data on test machines; evidence kept for 90 days then deleted |
| Reporting | Findings to CISO and provider within 5 business days; provider may comment before final report |
| Legal | Testing outside these limits is unauthorised. The provider's terms of service forbid testing its platform without this written permission |
