#!/usr/bin/env bash
# Lab win-lab-06-03-03: autoscale for vmss-web (Azure CLI, run after 'az login').
# min 2 / max 4 / default 2; +1 when average CPU > 70 % over 5 min; -1 when < 30 % over 10 min; 5 min cool-down.
# Static review only - not executed.
set -euo pipefail

RG="${1:-rg-lab-0603-03}"
VMSS="${2:-vmss-web}"
NAME="as-${VMSS}"

az monitor autoscale create \
  --resource-group "$RG" --name "$NAME" \
  --resource "$VMSS" --resource-type Microsoft.Compute/virtualMachineScaleSets \
  --min-count 2 --max-count 4 --count 2 \
  --tags lab=win-lab-06-03-03

az monitor autoscale rule create \
  --resource-group "$RG" --autoscale-name "$NAME" \
  --condition "Percentage CPU > 70 avg 5m" --scale out 1 --cooldown 5

az monitor autoscale rule create \
  --resource-group "$RG" --autoscale-name "$NAME" \
  --condition "Percentage CPU < 30 avg 10m" --scale in 1 --cooldown 5

az monitor autoscale show --resource-group "$RG" --name "$NAME" \
  --query "{min:profiles[0].capacity.minimum,max:profiles[0].capacity.maximum,rules:length(profiles[0].rules)}" -o table
