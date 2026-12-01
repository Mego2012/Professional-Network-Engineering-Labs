# TS-INT-001 — 802.1X authentication fails for all wired clients on a new access switch

| Item | Value |
|---|---|
| Domain | Integrated (Cisco 802.1X ↔ Microsoft NPS) |
| Difficulty | Expert |
| Systems | ASW1 (IOSvL2, authenticator, 10.0.99.11), DSW1 (gateway), NPS01 (10.0.100.20, Windows Server 2022), DC01 |
| Related module | [Windows Server — NPS, RADIUS and Remote Access](../../../windows-server/03-network-services/03-nps-radius-and-remote-access/) |
| Validation status | Static review — not executed on an emulator or lab host |

## Scenario

```mermaid
flowchart LR
    PC["PC (supplicant)<br/>PEAP-MSCHAPv2"] -- "EAPOL, Gi0/1" --> ASW1["ASW1 authenticator<br/>RADIUS source Vlan99 10.0.99.11"]
    ASW1 -- "trunk Gi0/0 ⇄ DSW1 Gi0/0" --- DSW1["DSW1<br/>Vlan99 10.0.99.1<br/>Vlan100 10.0.100.1"]
    DSW1 --- NPS["NPS01 10.0.100.20<br/>RADIUS client 'ASW1' = 10.0.99.12 (fault)"]
    NPS -- "LDAP/Kerberos" --- DC["DC01 10.0.100.10"]
```

ASW1 replaced an older switch (10.0.99.12) last night. The new switch was given the
next free management address 10.0.99.11.

> **Ticket #8010:** "Nobody on the 3rd floor can get on the wired network this
> morning. Laptops say *Authentication failed*. The old switch worked."

## Symptoms

| Works | Does not work |
|---|---|
| Switch management (SSH to 10.0.99.11), uplink and VLANs | Every 802.1X port stays *Unauthorized*; PCs get no IP in VLAN 10 |
| 802.1X on other floors (other switches → same NPS) | `show aaa servers` on ASW1 shows timeouts / server DEAD |
| NPS01 reachable from ASW1 (`ping 10.0.100.20 source Vlan99`) | NPS01 has no event 6272/6273 for ASW1 clients |

## Diagnostic Commands

Work from the client toward the server; the RADIUS exchange is the hinge.

**1. Port session on ASW1.**

```text
ASW1# show authentication sessions interface GigabitEthernet0/1 details
            Interface:  GigabitEthernet0/1
          MAC Address:  0050.7966.6801
               Status:  Unauthorized
               Domain:  UNKNOWN
       Oper host mode:  multi-domain
     Method status list:
       Method           State
       dot1x            Authc Failed
       mab              Not run
```

**2. RADIUS server state on ASW1.**

```text
ASW1# show aaa servers
RADIUS: id 1, priority 1, host 10.0.100.20, auth-port 1812, acct-port 1813
     State: current DEAD, duration 212s, previous duration 0s
     Dead: total time 1290s, count 6
     Authen: request 42, timeouts 42, failover 0, retransmission 30
             Response: accept 0, reject 0, challenge 0
```

42 requests, **42 timeouts**, no response of any kind → the server is silently
discarding them (or they never arrive).

**3. Prove the path and the source address.**

```text
ASW1# show running-config | include radius source
ip radius source-interface Vlan99
ASW1# ping 10.0.100.20 source Vlan99
!!!!!
ASW1# test aaa group RADIUS-NPS labuser legacy
Password: (entered interactively)
Trying to authenticate with Servergroup RADIUS-NPS
User was not authenticated  (no response from server)
```

**4. NPS side — System log events from source "NPS".**

```powershell
Get-WinEvent -ComputerName NPS01 -FilterHashtable @{LogName='System'; ProviderName='NPS'; StartTime=(Get-Date).AddHours(-2)} |
    Group-Object Id | Select Count, Name
Get-WinEvent -ComputerName NPS01 -FilterHashtable @{LogName='System'; ProviderName='NPS'; Id=13} -MaxEvents 1 | Format-List Message
```

```text
Event 13: A RADIUS message was received from the invalid RADIUS client IP address 10.0.99.11.
```

NPS discards packets from addresses that are not configured RADIUS clients — no
reply, hence the timeouts. Compare with the client list:

```text
PS C:\> Get-NpsRadiusClient | Select Name, Address, Enabled
Name  Address     Enabled
----  -------     -------
ASW1  10.0.99.12  True
WLC1  10.0.99.20  True
```

**5. After correcting the address — the second fault appears.**

```text
Event 18: An Access-Request message was received from RADIUS client 10.0.99.11 with a
Message-Authenticator attribute that is not valid.

ASW1# show aaa servers | include Authen|Response
     Authen: request 6, timeouts 6, failover 0, retransmission 4
             Response: accept 0, reject 0, challenge 0
```

Event 18 means NPS recognises the client but cannot validate the
Message-Authenticator (HMAC-MD5 keyed with the shared secret) — **the keys differ**.
(The configs show both keys only as `CHANGE_ME_LAB_ONLY`; in production the values
live in a password vault.)

**6. Optional — confirm the policy path once RADIUS works.**

```powershell
Get-WinEvent -ComputerName NPS01 -FilterHashtable @{LogName='Security'; Id=6272,6273} -MaxEvents 5 |
    Select TimeCreated, Id
```

6272 = access granted, 6273 = denied (its *Reason Code* then points to policy,
certificate or credential problems — a different class of fault).

## Root Cause Analysis

| Layer | Fault | Evidence |
|---|---|---|
| NPS client definition | RADIUS client "ASW1" still has the old switch's address 10.0.99.12; requests from 10.0.99.11 are discarded | NPS event 13, switch timeouts, server DEAD |
| Shared secret | The key typed on the new ASW1 and the NPS client secret differ | NPS event 18 once the address was fixed |

**Root cause:** the switch replacement procedure did not update NPS: the RADIUS client
entry kept the old IP address, and the shared secret entered on ASW1 does not match
NPS01's. See [`broken/NPS01-RadiusClients-Broken.md`](broken/NPS01-RadiusClients-Broken.md)
and the comment in [`broken/ASW1.cfg`](broken/ASW1.cfg).

## Correction

NPS01 — run [`fixed/Repair-NpsRadiusClient.ps1`](fixed/Repair-NpsRadiusClient.ps1)
(secret entered with `Read-Host -AsSecureString` from the vault):

```diff
 NPS01 RADIUS client "ASW1"
-Address: 10.0.99.12
+Address: 10.0.99.11
-Shared secret: <value A>
+Shared secret: <same value as configured on ASW1>
```

ASW1 — re-enter the key from the vault so both sides are provably identical
([`fixed/ASW1.cfg`](fixed/ASW1.cfg)):

```text
ASW1(config)# radius server NPS01
ASW1(config-radius-server)# key CHANGE_ME_LAB_ONLY
```

Fault reproduction for the lab: [`broken/Set-LabNpsClientFault.ps1`](broken/Set-LabNpsClientFault.ps1).

## Verification

```text
ASW1# test aaa group RADIUS-NPS labuser legacy
User successfully authenticated

ASW1# show aaa servers | include State|Response
     State: current UP, duration 95s, previous duration 1290s
             Response: accept 3, reject 0, challenge 18

ASW1# show authentication sessions
Interface    MAC Address    Method  Domain  Status  Fg Session ID
Gi0/1        0050.7966.6801 dot1x   DATA    Auth       0A00630B0000001A2B3C4D5E
Gi0/1        00e0.b0f1.2a01 mab     VOICE   Auth       0A00630B0000001B2B3C4D5F
```

NPS01 Security log shows event **6272** (*Network Policy Server granted access to a
user*) for the test users; PCs receive 10.0.10.x leases.

## Lessons Learned

- RADIUS failures split cleanly: **timeouts + event 13** = unknown client (address or
  source-interface), **event 18** = shared secret mismatch, **6273** = policy/
  credential problem.
- Always pin `ip radius source-interface` and record that address in NPS.
- Make "update NPS client" a mandatory step of the switch-replacement runbook, or use
  subnet-based RADIUS clients.
- Store RADIUS secrets in a vault, paste them on both sides, never type them.
- Configure a critical/fail-open VLAN (`authentication event server dead action
  authorize vlan`) so a RADIUS outage does not take a whole floor offline.
