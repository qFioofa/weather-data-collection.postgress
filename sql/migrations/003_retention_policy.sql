CREATE TABLE IF NOT EXISTS weather_measurement_hist (
    measured_at TIMESTAMPTZ NOT NULL,
    city_id INTEGER NOT NULL REFERENCES ru_city (id) ON DELETE CASCADE,
    param_id INTEGER NOT NULL REFERENCES weather_param (id) ON DELETE CASCADE,
    value NUMERIC NOT NULL,
    PRIMARY KEY (city_id, param_id, measured_at)
)
PARTITION BY
    RANGE (measured_at);

CREATE OR REPLACE FUNCTION ensure_hist_partition (p_day DATE) RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    part_name TEXT := 'weather_measurement_hist_' || to_char(p_day, 'YYYYMMDD');
BEGIN
    EXECUTE format(
        'CREATE TABLE IF NOT EXISTS %I PARTITION OF weather_measurement_hist '
        'FOR VALUES FROM (%L) TO (%L)',
        part_name, p_day, p_day + 1);
END;
$$;

CREATE OR REPLACE FUNCTION move_to_history () RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    cutoff TIMESTAMPTZ := now() - INTERVAL '30 minutes';
    d      DATE;
BEGIN
    FOR d IN
        SELECT DISTINCT measured_at::date
        FROM weather_measurement
        WHERE measured_at < cutoff
    LOOP
        PERFORM ensure_hist_partition(d);
    END LOOP;

    WITH moved AS (
        DELETE FROM weather_measurement
        WHERE measured_at < cutoff
        RETURNING measured_at, city_id, param_id, value
    )
    INSERT INTO weather_measurement_hist (measured_at, city_id, param_id, value)
    SELECT measured_at, city_id, param_id, value FROM moved
    ON CONFLICT (city_id, param_id, measured_at) DO NOTHING;
END;
$$;

SELECT
    ensure_hist_partition (current_date);

SELECT
    ensure_hist_partition (current_date + 1);

SELECT
    cron.schedule (
        'weather_retention',
        '* * * * *',
        $$SELECT move_to_history();$$
    );

SELECT
    cron.schedule (
        'weather_hist_partition',
        '30 23 * * *',
        $$SELECT ensure_hist_partition((now() + INTERVAL '1 day')::date);$$
    );
