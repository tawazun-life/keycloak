#!/bin/bash
# Runs once, when the PostgreSQL data volume is first initialised (docker-entrypoint-initdb.d).
# Creates the Keycloak database with its own owner role, and a read-only monitoring role for
# postgres-exporter, so that neither connects as the postgres superuser.
#
# Changing the passwords in .env later does not update these roles; use ALTER ROLE for that.
set -euo pipefail

# Passwords are passed as psql variables, so quotes or other special characters in them
# cannot break the SQL.
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname postgres \
     -v app_db="$KEYCLOAK_DB_NAME" \
     -v app_user="$KEYCLOAK_DB_USERNAME" \
     -v app_password="$KEYCLOAK_DB_PASSWORD" \
     -v monitor_password="$POSTGRES_EXPORTER_PASSWORD" <<'SQL'
CREATE ROLE :"app_user" LOGIN PASSWORD :'app_password';
CREATE DATABASE :"app_db" OWNER :"app_user" ENCODING 'UTF8';
REVOKE ALL ON DATABASE :"app_db" FROM PUBLIC;

CREATE ROLE postgres_exporter LOGIN PASSWORD :'monitor_password';
GRANT pg_monitor TO postgres_exporter;
SQL
