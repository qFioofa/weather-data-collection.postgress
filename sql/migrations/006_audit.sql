CREATE EXTENSION IF NOT EXISTS pgaudit;

CREATE ROLE auditor NOLOGIN;

ALTER DATABASE postgres
SET
    pgaudit.role = 'auditor';

GRANT INSERT,
UPDATE,
DELETE ON ru_city,
ru_city_sight TO auditor;

GRANT
SELECT
    ON weather_measurement,
    weather_measurement_hist TO auditor;