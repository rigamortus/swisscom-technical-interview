#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
umask 077
# Refuse to overwrite credentials used by an existing database or Keycloak.
set -o noclobber
{
  for name in POSTGRES_PASSWORD KEYCLOAK_ADMIN_PASSWORD KEYCLOAK_CLIENT_SECRET DEMO_PASSWORD DEMO2_PASSWORD; do
    credential=$(openssl rand -hex 24)
    printf '%s=%s\n' "$name" "$credential"
  done
} > .env
echo 'Created .env with fresh local credentials (ignored by Git).'
