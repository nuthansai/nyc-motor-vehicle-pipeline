SELECT DISTINCT
    {{ dbt_utils.generate_surrogate_key(["collision_id"]) }} AS crash_sk,
    collision_id                                             AS collision_id,
    contributing_factor_vehicle_1,
    contributing_factor_vehicle_2,
    crash_timestamp,
    vehicle_type_1,
    vehicle_type_2,
    vehicle_category_1,
    vehicle_category_2,
    latitude,
    longitude,
    zip_code
FROM {{ ref("int_crashes_weather_joined") }}
WHERE hourly_time_nyc >= TIMESTAMP '2025-09-01 00:00:00'
