# Weather Collection (PostgreSQL time-series pipeline)

![PostgreSQL](https://img.shields.io/badge/PostgreSQL-17-blue)
![TimescaleDB](https://img.shields.io/badge/TimescaleDB-hypertable-2DD4BF)
![pg_cron](https://img.shields.io/badge/pg_cron-scheduler-FFB74D)
![pgaudit](https://img.shields.io/badge/pgaudit-audit-F87171)
![Python](https://img.shields.io/badge/Python-3.12-3776AB)
![Docker](https://img.shields.io/badge/Docker-Compose-2496ED)
![License](https://img.shields.io/badge/License-All_Rights_Reserved-F87171)

**Стек:** PostgreSQL 17 · TimescaleDB · pg_cron · pgaudit · pgsql-http · PL/pgSQL · Python 3.12 (pg8000, pandas, seaborn) · Docker · Makefile.

Автоматизированный контур сбора погоды: каждые 3 минуты опрашивает open-meteo.com по 30 городам России, хранит данные как time-series в hypertable TimescaleDB, по retention-политике архивирует их в партиционированную по дням историю, выставляет аналитические VIEW и строит дашборды по каждому городу.

- **Спроектировал и реализовал конвейер сбора погоды**: **30 городов России** с open-meteo.com каждые 3 минуты через `pg_cron` + `pgsql-http` — вызов внешнего API прямо из SQL.
- **Построил time-series хранилище на TimescaleDB**: hypertable `weather_measurement` (EAV-модель, chunk 1 день, PK `city_id + param_id + measured_at`) с upsert-вставкой.
- **Внедрил retention-политику 30 минут**: `move_to_history()` переносит старые строки в партиционированную по дням историю `weather_measurement_hist` с проактивным созданием партиций (`ensure_hist_partition`) — оперативный слой остаётся лёгким.
- **Автоматизировал аналитический слой**: динамический генератор VIEW `v_*` на каждый параметр (динамический SQL + синк каждые 5 минут) — отчётные представления создаются без ручных DDL.
- **Обеспечил производительность**: **4 BTree-индекса** на оперативном и историческом слоях (`city_id, param_id, measured_at DESC`) — быстрые выборки по городам и параметрам.
- **Встроил аудит через pgaudit**: выделенная роль `auditor` (NOLOGIN) логирует `INSERT/UPDATE/DELETE` справочников и `SELECT` по измерениям — полная трасса обращений.
- **Автоматизировал развёртывание**: Docker-образ `postgres:17.1` с расширениями (timescaledb, pg_cron, pgaudit, pgsql-http) и авто-применением миграций → сидов → проверок через `docker-entrypoint-initdb.d`.
- **Оркестрировал весь контур Makefile'ом**: **11 целей** (`db-up`, `migrate`, `seed`, `verify`, `collect`, `dashboard`, `psql`, ...) — поднятие БД, миграции и отчёты одной командой.
- **Загрузил НСИ**: 30 городов (гео-координаты, гербы в `BYTEA`, население, описание) и достопримечательности — воспроизводимые сиды.
- **Реализовал визуализацию**: Python-генератор дашбордов по каждому городу (`pg8000` + `pandas` + `seaborn`) — временные ряды в PNG без внешних BI-систем.
- **Покрыл целостность и аудит** смоук-проверкой `verify/audit.sql`: отслеживаемые операции фиксируются pgaudit под ролью `auditor`.

## Архитектура

<p align="center">
  <img src="diagrams/architecture.png" alt="Архитектура">
</p>

Вся обработка живёт внутри PostgreSQL: `fetch_weather()` раз в 3 минуты (pg_cron) опрашивает open-meteo и пишет в оперативную hypertable; retention раз в минуту переносит данные старше 30 минут в партиционированную историю; авто-синк каждые 5 минут держит VIEW `v_*` актуальными. Python-дашборд читает представления и строит графики по каждому городу.

## Технологический стек

<p align="center">
  <img src="diagrams/stack.png" alt="Технологический стек">
</p>

## Структура проекта

<p align="center">
  <img src="diagrams/structure.png" alt="Структура проекта">
</p>

```
.
├── postgres/
│   ├── Dockerfile               # postgres:17.1 + расширения, healthcheck
│   └── init/00_init.sh          # авто-применение миграций, сидов, проверок
├── sql/
│   ├── migrations/              # 001..006: НСИ, hypertable, retention, VIEW, индексы, аудит
│   ├── seed/                    # 001..003 + gerbs/ (30 городов, гербы, параметры)
│   └── verify/audit.sql         # смоук-проверка аудита
├── dashboards/                  # main.py, requirements.txt, plots/
├── Makefile                     # 11 целей оркестрации
├── .env.example
└── .dockerignore
```

## Технические команды

```bash
cp .env.example .env            # при необходимости откорректируйте порт/пароль

make db-up                      # собрать образ и поднять БД (миграции и сиды — автоматом)
make migrate                    # применить миграции sql/migrations/*.sql
make seed                       # загрузить справочники (города, гербы, параметры)
make collect                    # однократный запуск fetch_weather()
make verify                     # проверки целостности и аудита
make dashboard                  # построить графики в dashboards/plots
make psql                       # интерактивная сессия psql
make logs                       # логи контейнера
make reset                      # пересоздать БД с нуля (деструктивно)

# Пересборка диаграмм
plantuml -tpng diagrams/*.puml
```

## Сервисы

<p align="center">
  <img src="diagrams/services.png" alt="Сервисы и адреса">
</p>

| Сервис | Хост:порт | Что внутри |
| --- | --- | --- |
| `weather-pg` | `localhost:5433` | PostgreSQL 17 + расширения, volume с данными |
| open-meteo.com | `HTTPS 443` | внешний источник погоды (HTTP из SQL) |
| Python-дашборд | host-сеть (`PGHOST=127.0.0.1`) | `make dashboard` → `dashboards/plots` |

Порт БД — `5433` (переопределяется в `.env` через `PGPORT`).

## Интерфейс (SQL и планировщик)

<p align="center">
  <img src="diagrams/api.png" alt="SQL-интерфейс">
</p>

Вместо REST — контракт на уровне СУБД: 5 процедур, 4 задачи `pg_cron`, автогенерируемые VIEW `v_*` и роль аудита. Схема и функции описаны в `sql/migrations/`, состав сидов — в `sql/seed/`.

## Лицензия

[All Rights Reserved](./LICENSE) © 2026