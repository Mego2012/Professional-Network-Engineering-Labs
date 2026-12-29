#!/usr/bin/env bash
# Lab 01-07 local "CI pipeline": the same security gates a CI job would run, in shift-left order.
# Usage: ./pipeline.sh insecure|fixed      (run from the lab directory)
# Tools (all free): gitleaks, bandit, trivy, hadolint. Each gate prints PASS/FAIL; any FAIL fails the build.
set -uo pipefail
mode="${1:-insecure}"
if [ "$mode" = "fixed" ]; then
  src="app/fixed"; dockerfile="app/fixed/Dockerfile"; iac="iac/fixed"; image="lab/invoice-api:fixed"
else
  src="app"; dockerfile="app/Dockerfile"; iac="iac"; image="lab/invoice-api:dev"
fi
fail=0
gate() {  # gate <name> <command...>
  local name="$1"; shift
  if "$@" > "reports/${name}.txt" 2>&1; then echo "PASS  ${name}"; else echo "FAIL  ${name} (see reports/${name}.txt)"; fail=1; fi
}
mkdir -p reports
gate secrets   gitleaks detect --source . --no-banner --redact
gate sast      bandit -q -r "$src" --severity-level medium --exclude "$src/fixed"
gate sca       trivy fs --quiet --scanners vuln --severity HIGH,CRITICAL --exit-code 1 --skip-dirs "$src/fixed" "$src"
gate dockerfile hadolint --failure-threshold warning "$dockerfile"
gate iac       trivy config --quiet --severity HIGH,CRITICAL --exit-code 1 "$iac"
if docker image inspect "$image" >/dev/null 2>&1; then
  gate image   trivy image --quiet --severity CRITICAL --exit-code 1 "$image"
else
  echo "SKIP  image (build $image first)"
fi
[ "$fail" -eq 0 ] && echo "BUILD PASSED" || echo "BUILD FAILED"
exit "$fail"
