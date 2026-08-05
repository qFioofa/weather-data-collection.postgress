#!/bin/sh
set -e

# Гербы городов кладём в каталог данных: сиды читают их через pg_read_binary_file.
mkdir -p "$PGDATA/gerbs"
cp /app/sql/seed/gerbs/* "$PGDATA/gerbs/"

# Порядок задаётся именами файлов: миграции -> сиды -> проверки.
for f in /app/sql/migrations/*.sql /app/sql/seed/*.sql /app/sql/verify/*.sql; do
    echo ">> применяю $f"
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" -f "$f"
done
