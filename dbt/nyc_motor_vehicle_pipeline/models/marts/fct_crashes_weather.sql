WITH fct_crashes_weather AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key(["collision_id"]) }} AS crash_sk,
        {{ dbt_utils.generate_surrogate_key(['hourly_time_nyc', 'borough']) }} AS weather_hour_sk,
        {{ dbt_utils.generate_surrogate_key(['hourly_time_nyc']) }} AS timestamp_sk,
        is_crash_hour,
        number_of_cyclist_injured,
        number_of_cyclist_killed,
        number_of_motorist_injured,
        number_of_motorist_killed,
        number_of_pedestrians_injured,
        number_of_pedestrians_killed,
        number_of_persons_injured,
        number_of_persons_killed
    FROM {{ ref("int_crashes_weather_joined") }}
    WHERE hourly_time_nyc >= TIMESTAMP '2025-09-01 00:00:00'
)

SELECT
    *
FROM fct_crashes_weather