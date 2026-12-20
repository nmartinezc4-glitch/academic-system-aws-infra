#!/bin/bash
set -euo pipefail

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<'EOSQL'
\getenv owner_pw SA_OWNER_PASSWORD
\getenv app_pw SA_APP_PASSWORD
\getenv db_name POSTGRES_DB

CREATE ROLE sa_owner LOGIN PASSWORD :'owner_pw';
CREATE ROLE sa_app LOGIN PASSWORD :'app_pw';
ALTER DATABASE :"db_name" OWNER TO sa_owner;
EOSQL
