# Active Directory Forest Structure

A **forest** is the security and schema boundary of Active Directory. It
contains one or more **domain trees**; each domain is a replication and
administrative boundary; **OUs** organise objects inside a domain for delegation
and Group Policy.

```mermaid
flowchart TB
    subgraph FOREST["Forest: corp.example.com (schema + configuration partitions shared)"]
        ROOT["Forest root domain<br/>corp.example.com<br/>Schema Master, Domain Naming Master<br/>Enterprise Admins, Schema Admins"]
        CHILD1["Child domain<br/>emea.corp.example.com"]
        CHILD2["Child domain<br/>apac.corp.example.com"]
        TREE2["Second tree<br/>lab.example.net"]
        ROOT -- "parent-child, two-way transitive" --- CHILD1
        ROOT -- "parent-child, two-way transitive" --- CHILD2
        ROOT -- "tree-root, two-way transitive" --- TREE2
    end
    EXT["Partner forest<br/>partner.example.org"]
    ROOT -. "forest trust, selective authentication" .- EXT
```

## Inside a domain

```mermaid
flowchart TB
    D["corp.example.com"]
    D --> T0["OU=Tier0<br/>DCs, PKI, AD admins"]
    D --> T1["OU=Tier1<br/>Member servers, server admins"]
    D --> T2["OU=Tier2<br/>Workstations, help desk"]
    D --> U["OU=Users"]
    U --> U1["OU=HQ"]
    U --> U2["OU=Branch1"]
    D --> G["OU=Groups<br/>GG_ (global) / DL_ (domain local)"]
    D --> SA["OU=ServiceAccounts<br/>gMSAs"]
```

## Key facts

| Concept | Scope | Notes |
|---|---|---|
| Schema / Configuration partitions | Forest | Replicated to every DC in the forest |
| Domain partition | Domain | Replicated to DCs of that domain |
| Global Catalog | Forest | Partial replica of all domains; needed for logon (universal groups) |
| Schema Master, Domain Naming Master | One per forest | Forest-wide FSMO roles |
| RID, PDC Emulator, Infrastructure Master | One per domain | PDC emulator is also the domain time source |
| Trusts within a forest | Automatic | Two-way, transitive |
| Group nesting (AGDLP) | — | Accounts → Global groups → Domain Local groups → Permissions |

Taught in: [Windows 02-01 — AD DS Deployment](../../windows-server/02-active-directory/01-adds-deployment/README.md) ·
[02-04 — FSMO and Replication](../../windows-server/02-active-directory/04-fsmo-and-replication/README.md) ·
[02-05 — Trusts and DNS Integration](../../windows-server/02-active-directory/05-trusts-and-dns-integration/README.md).
