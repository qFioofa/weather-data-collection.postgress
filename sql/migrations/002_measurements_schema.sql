CREATE EXTENSION IF NOT EXISTS timescaledb;

CREATE EXTENSION IF NOT EXISTS http;

CREATE EXTENSION IF NOT EXISTS pg_cron;

CREATE TABLE IF NOT EXISTS weather_param (
    id SERIAL PRIMARY KEY,
    code TEXT NOT NULL UNIQUE,
    display_name TEXT NOT NULL,
    unit TEXT
);

CREATE TABLE IF NOT EXISTS weather_measurement (
    measured_at TIMESTAMPTZ NOT NULL,
    city_id INTEGER NOT NULL REFERENCES ru_city (id) ON DELETE CASCADE,
    param_id INTEGER NOT NULL REFERENCES weather_param (id) ON DELETE CASCADE,
    value NUMERIC NOT NULL,
    PRIMARY KEY (city_id, param_id, measured_at)
);

SELECT
    create_hypertable (
        'weather_measurement',
        'measured_at',
        chunk_time_interval => INTERVAL '1 day',
        if_not_exists => TRUE
    );

CREATE OR REPLACE FUNCTION fetch_weather () RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    c    RECORD;
    resp JSONB;
    cur  JSONB;
    ts   TIMESTAMPTZ;
    p    RECORD;
BEGIN
    -- дефолтного таймаута 1000 мс не хватает на TLS-рукопожатие с внешним API
    PERFORM http_set_curlopt('CURLOPT_CONNECTTIMEOUT', '5');
    PERFORM http_set_curlopt('CURLOPT_TIMEOUT_MS', '15000');

    FOR c IN SELECT id, latitude, longitude FROM ru_city LOOP
        SELECT content::jsonb INTO resp
        FROM http_get(format(
            'https://api.open-meteo.com/v1/forecast'
            '?latitude=%s&longitude=%s'
            '&current=temperature_2m,relative_humidity_2m,rain,wind_speed_10m,wind_direction_10m',
            c.latitude, c.longitude));

        cur := resp -> 'current';
        CONTINUE WHEN cur IS NULL;
        ts := (cur ->> 'time')::timestamptz;

        FOR p IN SELECT id, code FROM weather_param LOOP
            CONTINUE WHEN NOT (cur ? p.code);
            INSERT INTO weather_measurement (measured_at, city_id, param_id, value)
            VALUES (ts, c.id, p.id, (cur ->> p.code)::numeric)
            ON CONFLICT (city_id, param_id, measured_at)
                DO UPDATE SET value = EXCLUDED.value;
        END LOOP;
    END LOOP;
END;
$$;

SELECT
    cron.schedule (
        'weather_fetch',
        '*/3 * * * *',
        $$SELECT fetch_weather();$$
    );
