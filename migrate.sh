#!/bin/sh
set -eu

# Compose mounts the SQL directory and this script read-only in the PostgreSQL service.
export LC_ALL=C
migration_dir=/migrations
run_file=$(mktemp)
trap 'rm -f "$run_file"' EXIT

set -- "$migration_dir"/[0-9][0-9][0-9][0-9]_*.sql
if [ ! -f "$1" ]; then
    echo "Nenhuma migração encontrada em $migration_dir." >&2
    exit 1
fi

{
    cat <<'SQL'
SELECT pg_advisory_xact_lock(725419891, 1);
CREATE SCHEMA IF NOT EXISTS rumo_meta;
CREATE TABLE IF NOT EXISTS rumo_meta.schema_migrations (
    version integer PRIMARY KEY,
    filename text NOT NULL UNIQUE,
    sha256 text NOT NULL CHECK (sha256 ~ '^[0-9a-f]{64}$'),
    applied_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE TEMP TABLE migration_manifest (
    version integer PRIMARY KEY CHECK (version > 0),
    filename text NOT NULL UNIQUE,
    sha256 text NOT NULL
) ON COMMIT DROP;
SQL

    for path do
        filename=${path##*/}
        if ! printf '%s\n' "$filename" | grep -Eq '^[0-9]{4}_[a-z0-9]+(_[a-z0-9]+)*\.sql$'; then
            echo "Nome inválido para migração $filename." >&2
            exit 1
        fi
        version=${filename%%_*}
        checksum=$(sha256sum < "$path")
        checksum=${checksum%% *}
        printf "INSERT INTO migration_manifest VALUES (%s, '%s', '%s');\n" "$version" "$filename" "$checksum"
    done

    cat <<'SQL'
DO $migration_check$
DECLARE
    bad_filename text;
BEGIN
    SELECT applied.filename INTO bad_filename
      FROM rumo_meta.schema_migrations AS applied
      LEFT JOIN migration_manifest AS source USING (version)
     WHERE (applied.filename, applied.sha256)
           IS DISTINCT FROM (source.filename, source.sha256)
     ORDER BY applied.version
     LIMIT 1;
    IF FOUND THEN
        RAISE EXCEPTION 'Migração aplicada alterada ou ausente no checkout: %', bad_filename;
    END IF;

    SELECT source.filename INTO bad_filename
      FROM migration_manifest AS source
     WHERE source.version < (SELECT max(version) FROM rumo_meta.schema_migrations)
       AND NOT EXISTS (
           SELECT 1 FROM rumo_meta.schema_migrations AS applied WHERE applied.version = source.version
       )
     ORDER BY source.version
     LIMIT 1;
    IF FOUND THEN
        RAISE EXCEPTION 'Migração pendente fora de ordem: %', bad_filename;
    END IF;
END
$migration_check$;
SQL

    for path do
        filename=${path##*/}
        version=${filename%%_*}
        printf 'SELECT NOT EXISTS (SELECT 1 FROM rumo_meta.schema_migrations WHERE version = %s) AS pending ' "$version"
        printf '%s\n' '\gset' '\if :pending'
        printf '\\echo Aplicando %s\n\\i %s\n' "$filename" "$path"
        printf 'INSERT INTO rumo_meta.schema_migrations (version, filename, sha256) SELECT version, filename, sha256 FROM migration_manifest WHERE version = %s;\n' "$version"
        printf '\\else\n\\echo Já aplicada %s\n\\endif\n' "$filename"
    done
} > "$run_file"

psql -X --host=/var/run/postgresql --username="$POSTGRES_USER" --dbname="$POSTGRES_DB" \
    --set=ON_ERROR_STOP=1 --single-transaction --file="$run_file"
