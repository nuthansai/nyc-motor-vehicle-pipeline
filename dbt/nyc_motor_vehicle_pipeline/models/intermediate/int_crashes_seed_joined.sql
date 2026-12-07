{{
    config(
        materialized='ephemeral'
    )
}}


WITH int_crashes_seed_joined AS (
    SELECT
        c.borough,
        c.collision_id,
        c.contributing_factor_vehicle_1,
        c.contributing_factor_vehicle_2,
        c.crash_timestamp,
        DATE_TRUNC('HOUR', c.crash_timestamp)                            AS crash_hour_nyc,
        c.latitude,
        c.longitude,
        c.number_of_cyclist_injured,
        c.number_of_cyclist_killed,
        c.number_of_motorist_injured,
        c.number_of_motorist_killed,
        c.number_of_pedestrians_injured,
        c.number_of_pedestrians_killed,     
        c.number_of_persons_injured,
        c.number_of_persons_killed,
        c.zip_code,
        COALESCE(v1.standardized_vehicle_type, c.vehicle_type_code_1) AS vehicle_type_1,
        COALESCE(v2.standardized_vehicle_type, c.vehicle_type_code_2) AS vehicle_type_2,
        COALESCE(v1.vehicle_category, 'UNKNOWN')                      AS vehicle_category_1,
        COALESCE(v2.vehicle_category, 'UNKNOWN')                      AS vehicle_category_2
    FROM {{ ref("stg_mvc_crashes") }} c
    LEFT JOIN {{ ref("vehicle_type_mapping")}} v1 ON c.vehicle_type_code_1 = v1.raw_vehicle_type
    LEFT JOIN {{ ref("vehicle_type_mapping")}} v2 ON c.vehicle_type_code_2 = v2.raw_vehicle_type
)

SELECT
    *
FROM int_crashes_seed_joined