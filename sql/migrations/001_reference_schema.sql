CREATE DOMAIN latitude_t AS NUMERIC(8, 5) CHECK (VALUE BETWEEN -90 AND 90);

CREATE DOMAIN longitude_t AS NUMERIC(8, 5) CHECK (VALUE BETWEEN -180 AND 180);

CREATE TABLE IF NOT EXISTS ru_city (
    id SERIAL PRIMARY KEY,
    name TEXT NOT NULL UNIQUE,
    latitude latitude_t NOT NULL,
    longitude longitude_t NOT NULL,
    description TEXT,
    coat_of_arms BYTEA,
    citizen_count INTEGER CHECK (citizen_count >= 0)
);

CREATE TABLE IF NOT EXISTS ru_city_sight (
    id SERIAL PRIMARY KEY,
    city_id INTEGER NOT NULL REFERENCES ru_city (id) ON DELETE CASCADE,
    place_name TEXT NOT NULL,
    description TEXT
);
