#!/bin/bash
set -e

KCADM=/opt/keycloak/bin/kcadm.sh
SERVER=http://keycloak:8080/auth

until $KCADM config credentials --server "$SERVER" --realm master --user "$KEYCLOAK_ADMIN" --password "$KEYCLOAK_ADMIN_PASSWORD" >/dev/null 2>&1; do
  echo "Waiting for Keycloak..."
  sleep 5
done

if ! $KCADM get clients -r master -q clientId=robb --fields clientId | grep -q robb; then
  $KCADM create clients -r master \
    -s clientId=robb \
    -s enabled=true \
    -s protocol=openid-connect \
    -s publicClient=false \
    -s standardFlowEnabled=true \
    -s directAccessGrantsEnabled=true \
    -s "secret=$KEYCLOAK_CLIENT_SECRET" \
    -s 'redirectUris=["http://localhost:8080/*"]' \
    -s 'webOrigins=["http://localhost:8080"]'
  echo "Created client robb"
fi

for u in demo demo2; do
  if ! $KCADM get users -r master -q username=$u --fields username | grep -q "\"$u\""; then
    $KCADM create users -r master -s username=$u -s enabled=true -s emailVerified=true \
      -s email=$u@example.com -s firstName=$u -s lastName=User
    $KCADM set-password -r master --username $u --new-password $u
    echo "Created user $u"
  fi
done
