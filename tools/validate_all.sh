#!/usr/bin/env bash
# Run every repository validator locally (same checks as CI).
# Usage: tools/validate_all.sh [paths...]   (default: whole repository)
set -uo pipefail
cd "$(dirname "$0")/.."
TARGETS=("${@:-.}")
status=0
run() { echo; echo "==> $*"; "$@" || status=1; }

run python3 tools/validate_structure.py "${TARGETS[@]}"
run python3 tools/check_links.py "${TARGETS[@]}"
run python3 tools/check_secrets.py "${TARGETS[@]}"
run python3 tools/lint_configs.py "${TARGETS[@]}"
run yamllint -s -c .yamllint "${TARGETS[@]}"
run python3 tools/check_json.py "${TARGETS[@]}"
run python3 -m compileall -q "${TARGETS[@]}"
if [[ "${TARGETS[*]}" == "." ]] && python3 -c "import pytest" 2>/dev/null; then run python3 -m pytest -q "${TARGETS[@]}"; fi
if command -v ruff >/dev/null; then run ruff check "${TARGETS[@]}"; fi
if [[ "${TARGETS[*]}" == "." ]]; then run python3 tools/build_indexes.py --check; fi
if command -v pwsh >/dev/null; then
  run pwsh -NoProfile -File tools/Test-PowerShellSyntax.ps1 "${TARGETS[@]}"
else
  echo; echo "==> pwsh not installed locally: PowerShell parsing runs in GitHub Actions"
fi
echo
if [[ $status -eq 0 ]]; then echo "ALL CHECKS PASSED"; else echo "SOME CHECKS FAILED"; fi
exit $status
