#!/usr/bin/env bash
# Syntax-check every Ansible playbook under automation/ (no device is contacted).
set -euo pipefail
cd "$(dirname "$0")/.."
mapfile -t books < <(find automation -path '*/playbooks/*.yml' -type f | sort)
if [[ ${#books[@]} -eq 0 ]]; then echo "no playbooks found"; exit 0; fi
status=0
for pb in "${books[@]}"; do
  dir=$(dirname "$(dirname "$pb")")
  inv="localhost,"
  [[ -f "$dir/inventory/hosts.yml" ]] && inv="$dir/inventory/hosts.yml"
  echo "==> $pb"
  ANSIBLE_CONFIG="$dir/ansible.cfg" ansible-playbook --syntax-check -i "$inv" "$pb" || status=1
done
exit $status
