WITH crashes AS (
    SELECT 
        *
    FROM {{ ref("int_crashes_seed_joined") }}
),

weather AS (
    SELECT 
        *
    FROM {{ ref("int_weather_hourly_nyc") }}
)

SELECT
    w.*,
    c.collision_id,
    COALESCE(c.contributing_factor_vehicle_1, 'NO CRASH')                     AS contributing_factor_vehicle_1,
    COALESCE(c.contributing_factor_vehicle_2, 'NO CRASH')                     AS contributing_factor_vehicle_2,
    c.crash_timestamp,
    c.crash_hour_nyc,
    c.latitude,
    c.longitude,
    COALESCE(c.number_of_cyclist_injured, 0)                                  AS number_of_cyclist_injured,
    COALESCE(c.number_of_cyclist_killed, 0)                                   AS number_of_cyclist_killed,
    COALESCE(c.number_of_motorist_injured, 0)                                 AS number_of_motorist_injured,
    COALESCE(c.number_of_motorist_killed, 0)                                  AS number_of_motorist_killed,
    COALESCE(c.number_of_pedestrians_injured, 0)                              AS number_of_pedestrians_injured,
    COALESCE(c.number_of_pedestrians_killed, 0)                               AS number_of_pedestrians_killed,     
    COALESCE(c.number_of_persons_injured, 0)                                  AS number_of_persons_injured,
    COALESCE(c.number_of_persons_killed, 0)                                   AS number_of_persons_killed,
    c.zip_code,
    COALESCE(c.vehicle_type_1, 'NO CRASH')                                    AS vehicle_type_1,
    COALESCE(c.vehicle_type_2, 'NO CRASH')                                    AS vehicle_type_2,
    COALESCE(c.vehicle_category_1, 'NO CRASH')                                AS vehicle_category_1,
    COALESCE(c.vehicle_category_2, 'NO CRASH')                                AS vehicle_category_2,
    CASE
        WHEN c.collision_id IS NOT NULL THEN true
        ELSE false
    END                                                                       AS is_crash_hour
FROM weather w
LEFT JOIN crashes c
    ON w.hourly_time_nyc = c.crash_hour_nyc
    AND w.borough = c.borough
