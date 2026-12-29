#!/usr/bin/env bash
# Security+ lab 01-04: manage the proxy allow list as code - branch, review, tag, deploy, back out.
# Creates a throw-away Git repository in a work directory. No system file is changed.
set -euo pipefail
LAB=$(cd "$(dirname "$0")/.." && pwd)
WORK=${1:-$PWD/proxy-config}
rm -rf "$WORK" && mkdir -p "$WORK" && cd "$WORK"
git init -q -b main
git config user.name "Lab Engineer"; git config user.email "engineer@corp.example.com"
mkdir -p conf.d docs
cp "$LAB/configs/allowlist.conf" conf.d/allowlist.inc
cp "$LAB/configs/intranet.conf" conf.d/intranet.conf
printf '# SOP-NET-07 Reverse proxy access list\nRevision 3. Allowed: HQ, BR1, management, partner.\n' > docs/SOP-NET-07.md
printf 'flowchart LR\n  HQ-->PROXY01\n  BR1-->PROXY01\n  PARTNER-->PROXY01\n' > docs/diagram.mmd
git add . && git commit -q -m "Baseline proxy configuration" && git tag pre-rfc-0412
echo "== baseline"; git log --oneline --decorate

git switch -q -c rfc-0412
cp "$LAB/configs/allowlist.conf.rfc-0412" conf.d/allowlist.inc
sed -i 's/Revision 3. Allowed: HQ, BR1, management, partner./Revision 4. Allowed: HQ, BR1, BR2, management. Denied: retired partner range./' docs/SOP-NET-07.md
sed -i 's/  PARTNER-->PROXY01/  BR2-->PROXY01\n  PARTNER-. denied .->PROXY01/' docs/diagram.mmd
git add . && git commit -q -m "RFC-0412: allow BR2, deny retired partner range; update SOP-NET-07 and diagram"
echo "== change under review (git diff main --stat)"; git diff main --stat
echo "== allow list diff"; git diff main -- conf.d/allowlist.inc | grep '^[-+][^-+]'

git switch -q main && git merge -q --no-ff rfc-0412 -m "Merge RFC-0412 (CAB 2027-01-11)" && git tag rfc-0412
echo "== deployed"; git log --oneline --decorate --graph | head -5

echo "== backout: return the running config to the pre-change tag without rewriting history"
git revert --no-edit -m 1 HEAD >/dev/null
git diff pre-rfc-0412 --stat -- conf.d && echo "(empty diff = config identical to pre-rfc-0412)"
git log --oneline | head -3
