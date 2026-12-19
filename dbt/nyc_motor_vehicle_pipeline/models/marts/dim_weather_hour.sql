WITH dim_weather_hour AS (
    SELECT
        *
    FROM {{ ref("int_weather_hourly_nyc")}}
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['hourly_time_nyc', 'borough']) }}                                 AS weather_hour_sk,
    borough,
    hourly_temperature_2m_c,
    hourly_precipitation_mm, 
    hourly_snowfall_cm, 
    hourly_snow_depth_m,
    hourly_dew_point_2m_c,
    hourly_wind_gusts_10m_kmh,
    hourly_weather_code,
    weather_description,

    CASE
        WHEN hourly_precipitation_mm = 0 THEN 'No Precipitation'
        WHEN hourly_precipitation_mm > 0 AND hourly_precipitation_mm <= 5 THEN 'Light Precipitation'
        WHEN hourly_precipitation_mm > 5 AND hourly_precipitation_mm <= 10 THEN 'Moderate Precipitation'
        ELSE 'Heavy Precipitation'
    END                                                                                                   AS precipitation_category,

    CASE
        WHEN hourly_precipitation_mm IS NULL THEN NULL
        WHEN hourly_precipitation_mm = 0 THEN 'Dry'
        WHEN COALESCE(LAG(hourly_precipitation_mm, 1) OVER (PARTITION BY borough ORDER BY hourly_time_nyc), 0) > 0 AND
        COALESCE(LAG(hourly_precipitation_mm, 2) OVER (PARTITION BY borough ORDER BY hourly_time_nyc), 0) > 0 THEN 'Wet - Sustained'
        ELSE 'Wet - Onset'

    END                                                                                                   AS precipitation_label,

    CASE 
        WHEN hourly_temperature_2m_c < -2 THEN 'Freezing'
        WHEN hourly_temperature_2m_c >= -2 AND hourly_temperature_2m_c < 2 THEN 'Near Freezing'
        WHEN hourly_temperature_2m_c >= 2 AND hourly_temperature_2m_c < 10 THEN 'Cold'
        WHEN hourly_temperature_2m_c >= 10 AND hourly_temperature_2m_c < 20 THEN 'Mild'
        ELSE 'Hot'
    END                                                                                                   AS temperature_category,

    CASE
    WHEN hourly_weather_code IN (0, 1, 2, 3) THEN 'Dry / Clear'
    WHEN hourly_weather_code IN (45, 48) THEN 'Fog'
    WHEN hourly_weather_code IN (51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82) THEN 'Rain'
    WHEN hourly_weather_code IN (71, 73, 75, 77, 85, 86) THEN 'Snow'
    WHEN hourly_weather_code IN (95, 96, 97, 99) THEN 'Thunderstorm'
    ELSE 'Other'
    END                                                                                                    AS weather_condition


FROM dim_weather_hour
WHERE hourly_time_nyc >= TIMESTAMP '2025-09-01 00:00:00'