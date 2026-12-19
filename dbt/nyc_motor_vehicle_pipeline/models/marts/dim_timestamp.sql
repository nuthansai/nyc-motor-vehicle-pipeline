WITH dim_timestamp AS (
    SELECT
        DISTINCT hourly_time_nyc
    FROM {{ ref("int_weather_hourly_nyc")}}
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['hourly_time_nyc']) }} AS timestamp_sk,
    hourly_time_nyc,
    EXTRACT(MONTH FROM hourly_time_nyc) AS month,
    EXTRACT(HOUR FROM hourly_time_nyc) AS hour_of_day,
    EXTRACT(DOW FROM hourly_time_nyc) AS day_of_week,
    CASE
        WHEN EXTRACT(DOW FROM hourly_time_nyc) IN (0, 6) THEN TRUE
        ELSE FALSE
    END AS is_weekend,
    DATE_FORMAT(hourly_time_nyc, 'FMMonth') AS month_name
FROM dim_timestamp
WHERE hourly_time_nyc >= TIMESTAMP '2025-09-01 00:00:00'
