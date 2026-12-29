#!/usr/bin/env bash
# Lab 04-04: create the 'corp' realm, groups, a password policy, required TOTP and two clients in Keycloak.
# Run on IDP01 inside the Keycloak directory. The admin password is prompted for (never stored here).
set -euo pipefail
KC=./bin/kcadm.sh
SERVER=http://10.0.110.30:8080
read -r -p "Keycloak admin user: " ADMIN
"$KC" config credentials --server "$SERVER" --realm master --user "$ADMIN"   # prompts for the password

"$KC" create realms -s realm=corp -s enabled=true \
  -s 'passwordPolicy="length(15) and maxLength(64) and notUsername and notEmail and passwordHistory(5)"' \
  -s bruteForceProtected=true -s failureFactor=5 -s waitIncrementSeconds=60

for g in sales finance helpdesk it-admins; do "$KC" create groups -r corp -s name="$g"; done

# Require TOTP for everybody (OTP policy: TOTP, SHA1, 6 digits, 30 s — authenticator-app compatible)
"$KC" update realms/corp -s otpPolicyType=totp -s otpPolicyAlgorithm=HmacSHA1 -s otpPolicyDigits=6 -s otpPolicyPeriod=30
"$KC" update authentication/required-actions/CONFIGURE_TOTP -r corp -s defaultAction=true -s enabled=true

# OIDC client for the demo shop and a SAML client for the wiki
"$KC" create clients -r corp -s clientId=shop -s protocol=openid-connect -s publicClient=false \
  -s 'redirectUris=["https://shop.corp.example.com/*"]' -s standardFlowEnabled=true -s directAccessGrantsEnabled=false
"$KC" create clients -r corp -s clientId=https://wiki.corp.example.com/saml -s protocol=saml \
  -s 'redirectUris=["https://wiki.corp.example.com/*"]' -s 'attributes."saml.assertion.signature"=true'

# Joiner: create jdoe in sales with a temporary password set interactively
"$KC" create users -r corp -s username=jdoe -s email=jdoe@corp.example.com -s enabled=true
"$KC" set-password -r corp --username jdoe --temporary    # prompts for the temporary password
JID=$("$KC" get users -r corp -q username=jdoe --fields id --format csv --noquotes)
GID=$("$KC" get groups -r corp -q search=sales --fields id --format csv --noquotes | head -1)
"$KC" update "users/$JID/groups/$GID" -r corp -s realm=corp -s userId="$JID" -s groupId="$GID" -n
echo "realm corp ready; jdoe must change the password and enrol TOTP at first login"
