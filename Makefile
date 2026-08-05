-include .env
export

DB          ?= weather-pg
IMAGE       ?= weather-pg
PGPORT      ?= 5433
PGPASSWORD  ?= postgres
DATABASE    ?= postgres
PGDATA       = /var/lib/postgresql/data
MIGRATIONS  := $(sort $(wildcard sql/migrations/*.sql))
SEEDS       := $(sort $(wildcard sql/seed/[0-9]*.sql))
VERIFIES    := $(sort $(wildcard sql/verify/*.sql))

PSQL = docker exec -u postgres $(DB) psql -d $(DATABASE)
run  = docker cp $(1) $(DB):/tmp/$$(basename $(1)) && $(PSQL) -v ON_ERROR_STOP=1 -f /tmp/$$(basename $(1))

.PHONY: db-up db-down migrate seed verify collect dashboard psql logs reset clean

db-up:
	docker build -t $(IMAGE) -f postgres/Dockerfile .
	@if ! docker ps -a --format '{{.Names}}' | grep -qx '$(DB)'; then \
		docker run -d --name $(DB) \
			-e POSTGRES_PASSWORD=$(PGPASSWORD) \
			-p $(PGPORT):5432 $(IMAGE); \
	else \
		docker start $(DB); \
	fi
	@until docker exec -u postgres $(DB) pg_isready -q; do sleep 1; done

db-down:
	-docker rm -f $(DB)

migrate:
	@for m in $(MIGRATIONS); do \
		echo ">> $$m"; \
		$(call run,$$m) || exit 1; \
	done

seed:
	docker cp sql/seed/gerbs $(DB):$(PGDATA)/gerbs
	docker exec $(DB) chown -R postgres:postgres $(PGDATA)/gerbs
	@for s in $(SEEDS); do \
		echo ">> $$s"; \
		$(call run,$$s) || exit 1; \
	done

verify:
	@for v in $(VERIFIES); do \
		echo ">> $$v"; \
		$(call run,$$v) || exit 1; \
	done

collect:
	$(PSQL) -c 'SELECT fetch_weather();'

dashboard:
	docker run --rm --network host \
		-e PGHOST=127.0.0.1 -e PGPORT=$(PGPORT) -e PGPASSWORD=$(PGPASSWORD) \
		-e PGDATABASE=$(DATABASE) \
		-v "$(CURDIR)/dashboards:/w" -w /w python:3.12-slim \
		sh -c "pip install -q -r requirements.txt && python main.py"
	-docker run --rm -v "$(CURDIR)/dashboards:/w" alpine chown -R $$(id -u):$$(id -g) /w/plots

psql:
	docker exec -it -u postgres $(DB) psql -d $(DATABASE)

logs:
	docker logs -f $(DB)

reset:
	$(MAKE) db-down
	$(MAKE) db-up

clean:
	-docker run --rm -v "$(CURDIR)/dashboards:/w" alpine rm -rf /w/plots