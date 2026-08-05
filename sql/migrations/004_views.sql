CREATE OR REPLACE FUNCTION create_param_view (p_code TEXT) RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    v_id   INTEGER;
    v_disp TEXT;
    v_name TEXT := 'v_' || p_code;
BEGIN
    SELECT id, display_name INTO v_id, v_disp
    FROM weather_param WHERE code = p_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'unknown weather param: %', p_code;
    END IF;

    EXECUTE format($f$
        CREATE OR REPLACE VIEW %I AS
        SELECT c.name        AS "Город",
               m.measured_at AS "Дата",
               m.value       AS %I
        FROM (
            SELECT city_id, measured_at, value
            FROM weather_measurement      WHERE param_id = %s
            UNION ALL
            SELECT city_id, measured_at, value
            FROM weather_measurement_hist WHERE param_id = %s
        ) m
        JOIN ru_city c ON c.id = m.city_id
        ORDER BY c.name, m.measured_at
    $f$, v_name, v_disp, v_id, v_id);
END;
$$;

CREATE OR REPLACE FUNCTION sync_param_views () RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    p RECORD;
BEGIN
    FOR p IN SELECT code FROM weather_param LOOP
        IF NOT EXISTS (
            SELECT 1 FROM pg_views WHERE viewname = 'v_' || p.code
        ) THEN
            PERFORM create_param_view(p.code);
        END IF;
    END LOOP;
END;
$$;

SELECT
    sync_param_views ();

SELECT
    cron.schedule (
        'weather_view_sync',
        '*/5 * * * *',
        $$SELECT sync_param_views();$$
    );
