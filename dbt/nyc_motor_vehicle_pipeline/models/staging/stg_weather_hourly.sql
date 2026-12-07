WITH stg_weather_hourly AS (
    SELECT *
    FROM {{ source('raw', 'weather_hourly') }}
)

SELECT
    UPPER(borough)                  AS borough,
    hourly_precipitation            AS hourly_precipitation_mm,
    hourly_time                     AS hourly_time_utc,
    hourly_temperature_2m           AS hourly_temperature_2m_c,
    hourly_snowfall                 AS hourly_snowfall_cm,
    hourly_rain                     AS hourly_rain_mm,
    hourly_wind_gusts_10m           AS hourly_wind_gusts_10m_kmh,
    hourly_weather_code,
    ingested_at
FROM stg_weather_hourly