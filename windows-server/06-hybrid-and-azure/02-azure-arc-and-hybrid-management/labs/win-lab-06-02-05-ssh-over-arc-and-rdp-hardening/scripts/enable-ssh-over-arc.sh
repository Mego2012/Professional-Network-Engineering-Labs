#!/usr/bin/env bash
# Lab win-lab-06-02-05-ssh-over-arc-and-rdp-hardening - Task 3.
# Prepares SSH access to an Arc-enabled server through the Arc hybrid connectivity service (no inbound port on the LAN)
# and opens a session. Run in Azure Cloud Shell, WSL or Git Bash with Azure CLI logged in (az login).
# Validation status: static review - not executed. The api-version below was current when written; if the call is
# rejected, check the "SSH access to Azure Arc-enabled servers" documentation, or simply run `az ssh arc`, which offers
# to create the endpoint and the SSH service configuration itself.
#
# Usage: ./enable-ssh-over-arc.sh <resource-group> <machine-name> '<domain\user>'
set -euo pipefail

RG="${1:-rg-lab-arc}"
MACHINE="${2:-SRV-ARC01}"
LOCAL_USER="${3:-corp\\adm-ssh}"
API="2023-03-15"

az extension add --name ssh --upgrade --only-show-errors
az provider register --namespace Microsoft.HybridConnectivity --wait

SUB="$(az account show --query id --output tsv)"
BASE="https://management.azure.com/subscriptions/${SUB}/resourceGroups/${RG}/providers/Microsoft.HybridCompute/machines/${MACHINE}/providers/Microsoft.HybridConnectivity/endpoints/default"

# 1. Default connectivity endpoint for the machine
az rest --method put --uri "${BASE}?api-version=${API}" --body '{"properties":{"type":"default"}}' --output none
# 2. Allow the SSH service on port 22 through that endpoint
az rest --method put --uri "${BASE}/serviceConfigurations/SSH?api-version=${API}" \
    --body '{"properties":{"serviceName":"SSH","port":22}}' --output none

echo "Endpoint ready. Opening SSH over Arc to ${MACHINE} as ${LOCAL_USER} (key from ~/.ssh is used if present)."
az ssh arc --resource-group "${RG}" --name "${MACHINE}" --local-user "${LOCAL_USER}"
