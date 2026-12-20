#!/bin/bash
set -euo pipefail

AQUI="$(cd "$(dirname "$0")" && pwd)"
SCHEMA_DIR="${SCHEMA_DIR:-$AQUI/../schema}"
DIR="$SCHEMA_DIR"
ORDEN="${SCHEMA_ORDER:-$AQUI/schema-order.txt}"
COMPOSE=(docker compose -f "$AQUI/compose.prod.yaml")

[ -f "$ORDEN" ] || { echo "Falta $ORDEN" >&2; exit 1; }

FILES=()
declare -A CON_SED=()
while read -r archivo opcion extra || [[ -n "${archivo:-}" ]]; do
  if [[ -z "${archivo:-}" || "$archivo" == \#* ]]; then
    continue
  fi
  [[ "$archivo" =~ ^[A-Za-z0-9_.-]+\.sql$ ]] || { echo "Nombre inválido: $archivo" >&2; exit 1; }
  [[ -z "${extra:-}" && ( -z "${opcion:-}" || "${opcion:-}" == "sed" ) ]] || { echo "Opción inválida en: $archivo" >&2; exit 1; }
  for previo in "${FILES[@]}"; do
    if [ "$previo" = "$archivo" ]; then
      echo "Repetido: $archivo" >&2
      exit 1
    fi
  done
  FILES+=("$archivo")
  if [ "${opcion:-}" = "sed" ]; then
    CON_SED["$archivo"]=1
  fi
done < "$ORDEN"

[ "${#FILES[@]}" -gt 0 ] || { echo "Lista vacía" >&2; exit 1; }

psql_owner() {
  "${COMPOSE[@]}" exec -T db sh -c 'exec psql -v ON_ERROR_STOP=1 -U sa_owner -d "$POSTGRES_DB" "$@"' sh "$@"
}

for f in "${FILES[@]}"; do
  [ -f "$DIR/$f" ] || { echo "Falta $f" >&2; exit 1; }
done

n=$(echo "SELECT count(*) FROM pg_tables WHERE schemaname NOT IN ('pg_catalog','information_schema');" | psql_owner -tA)
if [ "$n" != "0" ]; then
  echo "La base ya tiene $n tablas; no se carga nada." >&2
  exit 1
fi

for f in "${FILES[@]}"; do
  echo "== $f"
  if [ -n "${CON_SED[$f]:-}" ]; then
    sed 's/sistema_academico_dev/app/g' "$DIR/$f" | psql_owner -q
  else
    psql_owner -q < "$DIR/$f"
  fi
done
echo "Esquema cargado."
