WITH stg_weather_hourly AS (
    SELECT 
        *,
        ROW_NUMBER() OVER (
            PARTITION BY borough, hourly_time
            ORDER BY ingested_at DESC
        )                                       AS rn
    FROM {{ source('raw', 'weather') }}
)

SELECT
    UPPER(borough)                  AS borough,
    hourly_precipitation            AS hourly_precipitation_mm,
    CAST(hourly_time AS TIMESTAMP)  AS hourly_time_utc,                     
    hourly_temperature_2m           AS hourly_temperature_2m_c,
    hourly_snowfall                 AS hourly_snowfall_cm,
    hourly_dew_point_2m             AS hourly_dew_point_2m_c,
    hourly_snow_depth               AS hourly_snow_depth_m,
    hourly_wind_gusts_10m           AS hourly_wind_gusts_10m_kmh,
    hourly_weather_code,
    ingested_at
FROM stg_weather_hourly
WHERE rn = 1