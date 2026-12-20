#!/bin/bash
set -euo pipefail

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<'EOSQL'
\set owner_pw `cat /run/secrets/sa_owner_password`
\set app_pw `cat /run/secrets/sa_app_password`
\getenv db_name POSTGRES_DB

CREATE ROLE sa_owner LOGIN PASSWORD :'owner_pw';
CREATE ROLE sa_app LOGIN PASSWORD :'app_pw';
ALTER DATABASE :"db_name" OWNER TO sa_owner;
EOSQL
