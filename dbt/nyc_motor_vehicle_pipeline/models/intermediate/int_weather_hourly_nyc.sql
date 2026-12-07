WITH int_weather_hourly_nyc AS (
    SELECT
        w.borough,
        w.hourly_precipitation_mm,
        w.hourly_temperature_2m_c,
        w.hourly_time_utc,
        w.hourly_snowfall_cm,
        w.hourly_rain_mm,
        w.hourly_weather_code,
        w.hourly_wind_gusts_10m_kmh,
        w.hourly_time_utc AT TIME ZONE 'UTC' AT TIME ZONE 'America/New_York' AS hourly_time_nyc,
        wc.weather_description
    FROM {{ ref("stg_weather_hourly") }} w
    LEFT JOIN {{ ref("wmo_weather_codes") }} wc 
        ON w.hourly_weather_code = wc.weather_code
)

SELECT DISTINCT ON (hourly_time_nyc, borough)
    *
FROM int_weather_hourly_nyc