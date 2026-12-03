# TS-KSC-003 — USB block from the KES policy is not applied on Finance laptops

| Item | Value |
|---|---|
| Domain | Endpoint security (Kaspersky Security Center / KES) |
| Difficulty | Advanced |
| Systems | KSC01 (KSC 15.1), DC01, Finance desktops FIN-PC01/02, laptops FIN-LT01–03 (Windows 11, KES 12.x) |
| Related lab | [ksc-lab-03-01-policy-profiles-and-tasks](../../../kaspersky/03-policies-tasks-and-profiles/labs/ksc-lab-03-01-policy-profiles-and-tasks/README.md) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
flowchart TB
    P["Policy KES HQ Workstations (active)<br/>Profile 'Finance - block USB'<br/>rule: device in OU=Finance (child OUs: NO)"]
    subgraph AD["AD OU=Finance,OU=HQ"]
        PC["FIN-PC01, FIN-PC02<br/>(directly in OU=Finance)"]
        subgraph LT["OU=Laptops"]
            L["FIN-LT01..03"]
        end
    end
    P -- "matches" --> PC
    P -. "no match" .-> L
```

> **Ticket #KSC-2377 (Internal audit):** "During the quarterly check we copied a
> test file to a USB stick on a Finance laptop. This should be blocked according
> to policy SEC-014."

The AD team reorganised Finance two weeks ago and moved laptops to a new child
OU `OU=Laptops,OU=Finance,OU=HQ` for a separate power-management GPO.

## Symptoms

| Works | Does not work |
|---|---|
| FIN-PC01/02 block USB drives; *Device blocked* events in KSC | FIN-LT01–03 allow read/write to USB drives |
| Laptops are connected (recent *Last connected*), databases current | KSC device properties of FIN-LT01: active profiles — none |
| Other settings of `KES HQ Workstations` apply to laptops (scan schedule, exclusions) | No *Device blocked* events from laptops since the reorganisation |

## Diagnostic Commands

Work along the policy delivery chain: agent connected → policy applied → profile active → setting.

1. **Agent and KES on FIN-LT01** (lab script from Lab 03-01):

```text
PS C:\Lab> .\Test-KscPolicyApplication.ps1
Service_klnagent : Running
Service_avp      : Running
AgentServer      : KSC01.corp.example.com
AgentConnected   : True
```

   Delivery works → the problem is not connectivity.

2. **KSC console:** FIN-LT01 → *Applications* → KES → policy `KES HQ Workstations` applied; *Active policy profiles*: none. FIN-PC01 → active profile `Finance - block USB`.

3. **Profile activation rule:** open the profile → *Activation rules* → AD: *Device is in OU* `OU=Finance,OU=HQ,...`, **include child OUs: off** ([broken/PolicyProfile-FinanceUsb.json](broken/PolicyProfile-FinanceUsb.json)).

4. **AD reality** with [fixed/Get-KscOuRuleCoverage.ps1](fixed/Get-KscOuRuleCoverage.ps1):

```text
PS C:\> .\Get-KscOuRuleCoverage.ps1 -OrganizationalUnit 'OU=Finance,OU=HQ,DC=corp,DC=example,DC=com'
Computer ParentOU                                          ExactOuRule IncludeChildRule
-------- --------                                          ----------- ----------------
FIN-PC01 OU=Finance,OU=HQ,DC=corp,DC=example,DC=com               True             True
FIN-PC02 OU=Finance,OU=HQ,DC=corp,DC=example,DC=com               True             True
FIN-LT01 OU=Laptops,OU=Finance,OU=HQ,DC=corp,DC=example,DC=com   False             True
FIN-LT02 OU=Laptops,OU=Finance,OU=HQ,DC=corp,DC=example,DC=com   False             True
FIN-LT03 OU=Laptops,OU=Finance,OU=HQ,DC=corp,DC=example,DC=com   False             True
WARNING: 3 computer(s) are in child OUs and are NOT matched by an exact-OU rule: FIN-LT01, FIN-LT02, FIN-LT03
```

5. **Rule out other causes:** the base policy is *Active* (not inactive/out-of-office); Device Control is not locked in a parent policy with a conflicting value; the KES plug-in version matches the clients.

## Root Cause Analysis

The setting lives only in a **profile**. A profile changes a device's settings
only when its activation rule matches the data KSC has about that device. The
rule tests the device's AD OU **without child OUs**; after the move, laptops sit
in `OU=Laptops` below Finance and no longer match. The base policy (USB
allowed for HQ) applies to them instead. Nothing was wrong with connectivity,
the policy state or inheritance — a design assumption ("Finance OU is flat")
silently broke on an AD change.

## Correction

1. Profile `Finance - block USB` → activation rule → enable **Include child organizational units** (target: [fixed/PolicyProfile-FinanceUsb.json](fixed/PolicyProfile-FinanceUsb.json)).
2. Run AD polling (*Device discovery → Domain controllers → Start poll*) so KSC has current OU data.
3. Select Finance devices → *Force synchronization*.
4. Better long-term design (optional): activate by membership of a security group `GG-Finance-Devices` maintained with the device lifecycle, or by a KSC tag assigned by a tagging rule, rather than by OU structure that other teams change.

## Verification

- FIN-LT01 properties → active profile `Finance - block USB`.
- On FIN-LT01 insert a USB stick as a normal user: access blocked; KSC event *Operation with device blocked*.
- `Get-KscOuRuleCoverage.ps1` shows all Finance devices covered by the include-child rule.
- FIN-PC01/02 unchanged; non-Finance HQ devices still allow USB per base policy (no over-reach).

## Lessons Learned

- OU-based activation and moving rules depend on AD structure owned by other teams; add KSC rules to the AD change checklist, or use groups/tags instead.
- Audit controls by **effect** (test copy to USB) and not only by configuration; the configuration looked correct.
- When a setting "does not apply", check in order: agent connected → policy applied and active → profile active → setting/lock.
- Document every profile with its intent and rule in the change system; review after AD reorganisations.
