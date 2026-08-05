INSERT INTO
    weather_param (code, display_name, unit)
VALUES
    ('temperature_2m', 'Temperature (2 m)', '°C'),
    (
        'relative_humidity_2m',
        'Relative Humidity (2 m)',
        '%'
    ),
    ('rain', 'Rain', 'mm'),
    ('wind_speed_10m', 'Wind Speed (10 m)', 'km/h'),
    (
        'wind_direction_10m',
        'Wind Direction (10 m)',
        '°'
    )
ON CONFLICT (code) DO NOTHING;

SELECT
    fetch_weather ();

SELECT
    sync_param_views ();
