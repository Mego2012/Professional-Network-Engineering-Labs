# Sample output (representative)

Generated with `python3 napalm_inventory.py --offline sample-input/napalm-getters.json -o sample-output`.
BR1-R1 has no recorded data on purpose, so it appears under `errors` in
`inventory.json` and the run exits with code `1` — this is how an unreachable
device looks in a live run. Serial numbers, versions and uptimes are illustrative.
