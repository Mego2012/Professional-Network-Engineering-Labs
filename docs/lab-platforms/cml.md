# Building Labs in Cisco Modeling Labs (CML)

CML is Cisco's licensed emulator and the legal source of IOSv, IOSvL2, IOS XRv,
CSR1000v/Catalyst 8000v and NX-OSv images.

## Build a lab from `lab.yaml`

1. Create a new lab named after the lab `id`.
2. Add nodes from the *Node definitions* that match `image` (IOSv, IOSvL2, CAT8000V, …), named as in `nodes`.
3. Create the links from `links` using the listed interfaces.
4. In each node's *Config* tab, paste the matching `configs/final/<HOSTNAME>.cfg` before the first boot.
   CML applies it as the startup configuration (Day-0).
5. Start the lab. Use *External Connector* nodes for management access from your host.

CML lab topologies are YAML files too, but their schema differs from `lab.yaml`.
You can export your built lab (*Lab → Download lab*) for your own reuse.

## Automation

CML exposes a REST API and the `virl2_client` Python library. You can script
node and link creation directly from `lab.yaml`. See the
[automation section](../../automation/README.md) for patterns (credentials via
environment variables).
