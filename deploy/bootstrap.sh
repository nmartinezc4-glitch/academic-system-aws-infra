#!/bin/bash
# Uso (como root, en el servidor): bash bootstrap.sh <APP_DIGEST> <WEB_DIGEST>
set -euo pipefail
umask 077

[ "$(id -u)" -eq 0 ] || { echo "Ejecutar como root" >&2; exit 1; }
APP_DIGEST="${1:?falta APP_DIGEST}"
WEB_DIGEST="${2:?falta WEB_DIGEST}"

for d in "$APP_DIGEST" "$WEB_DIGEST"; do
  [[ "$d" =~ ^sha256:[0-9a-f]{64}$ ]] || { echo "Digest invalido: $d" >&2; exit 1; }
done

AQUI="$(cd "$(dirname "$0")" && pwd)"
RAIZ="$(dirname "$AQUI")"
S="$RAIZ/docker/secrets"
COMPOSE=(docker compose -f "$AQUI/compose.prod.yaml")

if [ -d "$S" ]; then
  echo "Los secretos ya existen; no se regeneran."
else
  if docker volume inspect sistema-academico_db-data >/dev/null 2>&1; then
    echo "Hay volumen de base de datos pero no secretos: las claves no coincidirian." >&2
    exit 1
  fi
  install -d -m 700 "$S"
  for n in postgres_password sa_owner_password sa_app_password; do
    openssl rand -hex 24 > "$S/$n"
  done
  openssl rand -hex 32 > "$S/app_secret"
  printf 'postgresql://sa_app:%s@db:5432/app?serverVersion=16&charset=utf8' "$(cat "$S/sa_app_password")" > "$S/database_url"
  chown 999:999 "$S/postgres_password" "$S/sa_owner_password" "$S/sa_app_password"
  chown 33:33 "$S/app_secret" "$S/database_url"
  chmod 400 "$S"/*
  echo "Secretos generados."
fi

TOKEN=$(curl -fsS -X PUT -H "X-aws-ec2-metadata-token-ttl-seconds: 60" http://169.254.169.254/latest/api/token)
ACC=$(curl -fsS -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/dynamic/instance-identity/document | grep accountId | tr -dc '0-9')
[ "${#ACC}" -eq 12 ] || { echo "No se obtuvo la cuenta" >&2; exit 1; }

NUEVO="$(mktemp)"
cat > "$NUEVO" <<ENV
REGISTRY=$ACC.dkr.ecr.us-east-1.amazonaws.com
APP_DIGEST=$APP_DIGEST
WEB_DIGEST=$WEB_DIGEST
POSTGRES_USER=app
APP_ENV=prod
ENV

if [ -f "$AQUI/.env" ] && ! cmp -s "$AQUI/.env" "$NUEVO"; then
  cp "$AQUI/.env" "$AQUI/.env.anterior"
fi
install -m 600 "$NUEVO" "$AQUI/.env"
rm -f "$NUEVO"

"${COMPOSE[@]}" config --quiet
"${COMPOSE[@]}" pull
"${COMPOSE[@]}" up -d --wait
"${COMPOSE[@]}" ps
echo "Listo. Si la base esta vacia, ejecutar: bash $AQUI/load-schema.sh"
