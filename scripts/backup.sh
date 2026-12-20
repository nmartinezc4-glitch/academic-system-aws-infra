#!/usr/bin/env bash
set -euo pipefail

BACKUP_DIR="${HOME}/backups"
STAMP="$(date +%F_%H%M%S)"
mkdir -p "${BACKUP_DIR}"

docker compose exec -T db pg_dump -U app -d app > "${BACKUP_DIR}/app-${STAMP}.sql"
docker compose exec -T db pg_dumpall -U app --globals-only > "${BACKUP_DIR}/globals-${STAMP}.sql"
docker run --rm \
  -v sistema-academico_uploads-data:/data:ro \
  -v "${BACKUP_DIR}:/backup" \
  alpine tar czf "/backup/uploads-${STAMP}.tar.gz" -C /data .

echo "Respaldos creados en ${BACKUP_DIR} con marca ${STAMP}"
