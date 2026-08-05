# Образ PostgreSQL 17 с расширениями для сбора и анализа погодных временных рядов:
#   timescaledb — гипертаблицы (time-series), pg_cron — планировщик,
#   pgaudit — аудит, pgsql-http — запросы к open-meteo прямо из SQL.
FROM postgres:17.1

# Расширения, подгружаемые при старте сервера (кладутся в postgresql.conf через initdb).
ENV POSTGRES_INITDB_ARGS="-c shared_preload_libraries=timescaledb,pg_cron,pgaudit -c cron.database_name=postgres"

RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        ca-certificates gnupg lsb-release wget curl \
        postgresql-17-cron postgresql-17-pgaudit \
        build-essential postgresql-server-dev-17 libcurl4-openssl-dev git; \
    echo "deb https://packagecloud.io/timescale/timescaledb/debian/ $(lsb_release -cs) main" \
        > /etc/apt/sources.list.d/timescaledb.list; \
    wget -qO- https://packagecloud.io/timescale/timescaledb/gpgkey \
        | gpg --dearmor -o /etc/apt/trusted.gpg.d/timescaledb.gpg; \
    apt-get update; \
    apt-get install -y --no-install-recommends timescaledb-2-postgresql-17; \
    git clone --depth 1 --branch v1.6.0 https://github.com/pramsey/pgsql-http.git /tmp/http; \
    make -C /tmp/http USE_PGXS=1 with_llvm=no && make -C /tmp/http USE_PGXS=1 with_llvm=no install; \
    apt-get purge -y --auto-remove build-essential postgresql-server-dev-17 git wget gnupg lsb-release; \
    rm -rf /tmp/http /var/lib/apt/lists/*

# Скрипты БД + init-скрипт: при первом старте контейнера автоматически
# применяются миграции, сиды и проверки (каталог docker-entrypoint-initdb.d).
COPY sql /app/sql
COPY postgres/init/ /docker-entrypoint-initdb.d/
RUN chmod +x /docker-entrypoint-initdb.d/*.sh

HEALTHCHECK --interval=5s --timeout=3s --start-period=10s --retries=10 \
    CMD pg_isready -U postgres -d postgres || exit 1
