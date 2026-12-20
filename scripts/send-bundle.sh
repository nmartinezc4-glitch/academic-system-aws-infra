#!/bin/bash
# Referencia: este script depende del repositorio original, donde el esquema SQL
# esta versionado junto con la aplicacion. En este repositorio, schema/ y
# deploy/schema-order.txt estan ignorados por Git, por lo que no se ejecuta tal cual.
# Empaqueta lo versionado, lo sube al bucket y deja la URL prefirmada en el portapapeles.
set -euo pipefail

PERFIL=sa-lab
REGION=us-east-1

command -v clip.exe >/dev/null || { echo "Falta clip.exe: no se imprime la URL" >&2; exit 1; }
cd "$(git rev-parse --show-toplevel)"
[ -z "$(git status --porcelain)" ] || { echo "Arbol de trabajo sucio" >&2; exit 1; }

SHORT="$(git rev-parse --short=7 HEAD)"
ARCH="/tmp/sa-bundle-$SHORT.tgz"
git archive --format=tar.gz -o "$ARCH" HEAD deploy docker/app-entrypoint.sh docker/db/init-prod schema

LISTA="$(tar tzf "$ARCH")"
if grep -qiE 'secret|\.env' <<<"$LISTA"; then
  echo "El paquete contiene algo sospechoso" >&2
  exit 1
fi

ACC=$(aws sts get-caller-identity --profile "$PERFIL" --query Account --output text)
B="sistema-academico-iac-deploy-$ACC"
aws s3 cp "$ARCH" "s3://$B/bundles/" --profile "$PERFIL" --region "$REGION"
URL=$(aws s3 presign "s3://$B/bundles/sa-bundle-$SHORT.tgz" --expires-in 600 --profile "$PERFIL" --region "$REGION")
printf '%s' "$URL" | clip.exe
echo "URL de 10 minutos en el portapapeles."
echo "SHA256=$(sha256sum "$ARCH" | cut -d' ' -f1)"
