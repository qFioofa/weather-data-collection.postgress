CREATE INDEX IF NOT EXISTS ix_wm_city_param_time ON weather_measurement (city_id, param_id, measured_at DESC);

CREATE INDEX IF NOT EXISTS ix_wm_param_time ON weather_measurement (param_id, measured_at DESC);

CREATE INDEX IF NOT EXISTS ix_wmh_city_param_time ON weather_measurement_hist (city_id, param_id, measured_at DESC);

CREATE INDEX IF NOT EXISTS ix_wmh_param_time ON weather_measurement_hist (param_id, measured_at DESC);
