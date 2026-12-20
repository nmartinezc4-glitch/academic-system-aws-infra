#!/bin/sh
set -eu
APP_SECRET="$(cat /run/secrets/app_secret)"
DATABASE_URL="$(cat /run/secrets/database_url)"
export APP_SECRET DATABASE_URL
exec docker-php-entrypoint "$@"
