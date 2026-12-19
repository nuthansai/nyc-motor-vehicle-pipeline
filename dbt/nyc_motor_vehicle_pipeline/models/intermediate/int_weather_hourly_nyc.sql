WITH int_weather_hourly_utc AS (
    SELECT
        w.borough,
        w.hourly_precipitation_mm,
        w.hourly_temperature_2m_c,
        w.hourly_time_utc,
        w.hourly_snowfall_cm,
        w.hourly_dew_point_2m_c,
        w.hourly_snow_depth_m,
        w.hourly_weather_code,
        w.hourly_wind_gusts_10m_kmh,
        CAST(w.hourly_time_utc AT TIME ZONE 'UTC' AT TIME ZONE 'America/New_York' AS TIMESTAMP) AS hourly_time_nyc,
        wc.weather_description
    FROM {{ ref("stg_weather_hourly") }} w
    LEFT JOIN {{ ref("wmo_weather_codes") }} wc 
        ON w.hourly_weather_code = wc.weather_code
),

int_weather_hourly_nyc AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY hourly_time_nyc, borough
            ORDER BY hourly_time_utc ASC
        ) AS rn
    FROM int_weather_hourly_utc
)

SELECT
    borough,
    hourly_precipitation_mm,
    hourly_temperature_2m_c,
    hourly_time_utc,
    hourly_snowfall_cm,
    hourly_dew_point_2m_c,
    hourly_snow_depth_m,
    hourly_weather_code,
    hourly_wind_gusts_10m_kmh,
    hourly_time_nyc,
    weather_description
FROM int_weather_hourly_nyc
WHERE rn = 1
