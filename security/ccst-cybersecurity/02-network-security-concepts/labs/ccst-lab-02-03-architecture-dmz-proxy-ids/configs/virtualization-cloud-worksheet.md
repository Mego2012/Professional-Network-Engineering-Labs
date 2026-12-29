# Worksheet — where would this architecture run? (objective 2.3: virtualization and cloud)

Answer for the lab you just built (FW1, WEB1, CL1, INET1 are virtual machines on one host).

| Question | Your answer |
|---|---|
| Which hypervisor type are you using (type 1 or type 2)? What runs below it? | |
| Which virtual network carries DMZ traffic? Could a VM on another virtual network reach WEB1 without passing FW1? | |
| Traffic between two VMs on the same virtual network never reaches FW1. Name this traffic and one control for it. | |
| A snapshot of WEB1 was taken 6 months ago. What is the risk of restoring it to production? | |
| Name two ways an attacker could reach the hypervisor management interface, and one control for each. | |

Move WEB1 to the cloud. For each model, mark who is responsible (Provider / Customer / Shared):

| Item | IaaS VM | PaaS web app | SaaS website builder |
|---|---|---|---|
| Physical data centre | | | |
| Hypervisor | | | |
| Guest OS patching | | | |
| Web server software | | | |
| Application code | | | |
| Firewall rules / security groups | | | |
| TLS certificate | | | |
| Admin accounts and MFA | | | |
| Customer data | | | |

Which line of the DMZ firewall policy becomes a cloud security-group rule, and which control replaces FW1's IDS?
