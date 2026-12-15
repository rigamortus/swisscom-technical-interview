#!/bin/bash
set -euo pipefail

: "${KEYCLOAK_ADMIN:?}" "${KEYCLOAK_ADMIN_PASSWORD:?}" "${KEYCLOAK_CLIENT_SECRET:?}"
: "${DEMO_PASSWORD:?}" "${DEMO2_PASSWORD:?}"

KCADM=/opt/keycloak/bin/kcadm.sh
SERVER=http://keycloak:8080/auth
REALM=shortener

until $KCADM config credentials --server "$SERVER" --realm master --user "$KEYCLOAK_ADMIN" --password "$KEYCLOAK_ADMIN_PASSWORD" >/dev/null 2>&1; do
  echo "Waiting for Keycloak..."
  sleep 5
done

if ! $KCADM get realms/$REALM >/dev/null 2>&1; then
  $KCADM create realms -s realm=$REALM -s enabled=true
fi

if ! $KCADM get clients -r "$REALM" -q clientId=robb --fields clientId | grep -q robb; then
  $KCADM create clients -r "$REALM" \
    -s clientId=robb \
    -s enabled=true \
    -s protocol=openid-connect \
    -s publicClient=false \
    -s standardFlowEnabled=true \
    -s directAccessGrantsEnabled=false \
    -s "secret=$KEYCLOAK_CLIENT_SECRET" \
    -s 'redirectUris=["http://localhost:8080/login/oauth2/code/robb"]' \
    -s 'webOrigins=["http://localhost:8080"]'
  echo "Created client robb"
fi

for u in demo demo2; do
  if ! $KCADM get users -r "$REALM" -q username=$u --fields username | grep -q "\"$u\""; then
    $KCADM create users -r "$REALM" -s username=$u -s enabled=true -s emailVerified=true \
      -s email=$u@example.com -s firstName=$u -s lastName=User
    password=$DEMO_PASSWORD
    if [[ "$u" == demo2 ]]; then password=$DEMO2_PASSWORD; fi
    $KCADM set-password -r "$REALM" --username "$u" --new-password "$password"
    echo "Created user $u"
  fi
done
