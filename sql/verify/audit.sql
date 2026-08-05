-- Смоук-тест аудита: выполняет отслеживаемые операции (INSERT/UPDATE/DELETE
-- по справочным таблицам, SELECT по оперативным и историческим данным) и
-- проверяет, что pgaudit фиксирует каждую из них под ролью auditor.

UPDATE ru_city
SET
    citizen_count = citizen_count + 1
WHERE
    name = 'Москва';

INSERT INTO
    ru_city_sight (city_id, place_name)
VALUES
    (
        (
            SELECT
                id
            FROM
                ru_city
            WHERE
                name = 'Москва'
        ),
        'Тест'
    );

DELETE FROM ru_city_sight
WHERE
    place_name = 'Тест';

SELECT
    *
FROM
    weather_measurement
LIMIT
    5;

SELECT
    *
FROM
    weather_measurement_hist
LIMIT
    5;

