#!/usr/bin/env bash
# Lab 04-03: build a throw-away Git repository that contains FAKE secrets for the secrets-scanning task.
# The fake values are assembled at run time so that this lab's own repository never contains them.
set -euo pipefail
dir="${1:-./sample-repo}"
rm -rf "$dir" && mkdir -p "$dir" && cd "$dir"
git init -q
git config user.email "dev@corp.example.com"
git config user.name "Lab Developer"
printf 'print("hello")\n' > app.py
git add app.py && git commit -qm "initial"
# commit 2: a developer pastes a cloud key and a database password into settings.py
printf 'AWS_ACCESS_KEY_ID = "%s%s"\nDB_PASSWORD = "%s"\n' "AKIA" "LAB0FAKE0KEY0001" "Winter$(date +%Y)!" > settings.py
git add settings.py && git commit -qm "add settings"
# commit 3: the developer "removes" the secrets — they stay in history
printf 'import os\nAWS_ACCESS_KEY_ID = os.environ["AWS_ACCESS_KEY_ID"]\nDB_PASSWORD = os.environ["DB_PASSWORD"]\n' > settings.py
git add settings.py && git commit -qm "move secrets to env"
# a private key file in the working tree (header only + random body, not a real key)
{ printf -- '-----BEGIN %s-----\n' "OPENSSH PRIVATE KEY"; head -c 300 /dev/urandom | base64; printf -- '-----END %s-----\n' "OPENSSH PRIVATE KEY"; } > deploy_key
echo "sample repository ready in $(pwd)"
