#!/usr/bin/env bash
# IDP (198.51.100.20) - create realm, group, users and the OIDC client with kcadm.sh (Keycloak 25+).
# Run after: KC_BOOTSTRAP_ADMIN_USERNAME=admin KC_BOOTSTRAP_ADMIN_PASSWORD=<prompted> kc.sh start ...
set -euo pipefail
KC=/opt/keycloak/bin/kcadm.sh
read -r -s -p "Keycloak admin password: " KCPASS; echo
"$KC" config credentials --server https://idp.example.com --realm master --user admin --password "$KCPASS"
"$KC" create realms -s realm=corp -s enabled=true
"$KC" create groups -r corp -s name=app1-users
"$KC" create clients -r corp -s clientId=ztna-app1 -s protocol=openid-connect -s publicClient=false \
  -s 'redirectUris=["https://app1.ztna.example.com/oauth2/callback"]' -s standardFlowEnabled=true
# add a "groups" claim (full path) so oauth2-proxy can enforce allowed_groups
CID=$("$KC" get clients -r corp -q clientId=ztna-app1 --fields id --format csv --noquotes)
"$KC" create "clients/$CID/protocol-mappers/models" -r corp -s name=groups -s protocol=openid-connect \
  -s protocolMapper=oidc-group-membership-mapper \
  -s 'config={"full.path":"true","id.token.claim":"true","access.token.claim":"true","userinfo.token.claim":"true","claim.name":"groups"}'
for u in alice bob; do
  "$KC" create users -r corp -s username="$u" -s enabled=true -s email="$u@corp.example.com" -s emailVerified=true
  read -r -s -p "Initial password for $u: " UPASS; echo
  "$KC" set-password -r corp --username "$u" --new-password "$UPASS" --temporary
done
GID=$("$KC" get groups -r corp -q search=app1-users --fields id --format csv --noquotes)
AID=$("$KC" get users -r corp -q username=alice --fields id --format csv --noquotes)
"$KC" update "users/$AID/groups/$GID" -r corp -n
echo "alice is in app1-users, bob is not. Read the client credential in the admin console (Clients > ztna-app1 > Credentials)."
