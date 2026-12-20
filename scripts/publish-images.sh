#!/bin/bash
# Uso: scripts/publish-images.sh [app] [web]   (sin argumentos: ambas)
set -euo pipefail

PERFIL=sa-lab
REGION=us-east-1

cd "$(git rev-parse --show-toplevel)"
[ -z "$(git status --porcelain)" ] || { echo "Arbol de trabajo sucio" >&2; exit 1; }
[ $# -gt 0 ] || set -- app web

TAG="git-$(git rev-parse --short=7 HEAD)"
ACC=$(aws sts get-caller-identity --profile "$PERFIL" --query Account --output text)
REG="$ACC.dkr.ecr.$REGION.amazonaws.com"
trap 'docker logout "$REG" >/dev/null 2>&1 || true' EXIT

for t in "$@"; do
  img="$REG/sistema-academico-iac/$t:$TAG"
  docker buildx build --pull --no-cache --provenance=false --sbom=false --target "$t" -t "$img" --load .
  trivy image --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 "$img"
done

aws ecr get-login-password --profile "$PERFIL" --region "$REGION" | docker login --username AWS --password-stdin "$REG"

for t in "$@"; do
  docker push "$REG/sistema-academico-iac/$t:$TAG"
  d=$(aws ecr describe-images --profile "$PERFIL" --region "$REGION" --repository-name "sistema-academico-iac/$t" \
        --image-ids "imageTag=$TAG" --query 'imageDetails[0].imageDigest' --output text)
  echo "${t^^}_DIGEST=$d"
done
