#!/usr/bin/env bash
# Security+ lab 01-09: publish the de-identified extract as a signed release.
# Hashes (SHA-256) give integrity per file; an Ed25519 signature over SHA256SUMS gives origin and non-repudiation.
# Usage: bash sign_release.sh <work-dir> <file>...      (creates release.key on first use - lab only)
set -euo pipefail
W=${1:?work dir}; shift
mkdir -p "$W/release" && cp "$@" "$W/release/" && cd "$W"
umask 077
[[ -f release.key ]] || { openssl genpkey -algorithm ED25519 -out release.key; openssl pkey -in release.key -pubout -out release.pub; }
( cd release && sha256sum -- * > ../SHA256SUMS )
openssl pkeyutl -sign -inkey release.key -rawin -in SHA256SUMS -out SHA256SUMS.sig
echo "== consumer side: verify signature, then hashes"
openssl pkeyutl -verify -pubin -inkey release.pub -rawin -in SHA256SUMS -sigfile SHA256SUMS.sig
( cd release && sha256sum -c ../SHA256SUMS )
echo "public key fingerprint (publish out of band): $(openssl pkey -pubin -in release.pub -outform DER | sha256sum | cut -c1-32)"
