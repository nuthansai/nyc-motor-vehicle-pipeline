WITH stg_mvc_crashes AS (
    SELECT 
        *,
        ROW_NUMBER() OVER (
            PARTITION BY collision_id
            ORDER BY ingested_at DESC
        )                                                               AS rn
    FROM {{ source('raw', 'mvc') }}
)

SELECT 
    UPPER(COALESCE(borough, 'UNKNOWN'))                                 AS borough,

    collision_id                                                        AS collision_id,

    UPPER(
        TRIM(
            REGEXP_REPLACE(
                COALESCE(contributing_factor_vehicle_1, 'UNKNOWN')
                , '\s+', ' ')
            )
        )                                                               AS contributing_factor_vehicle_1,

    UPPER(
        TRIM(
            REGEXP_REPLACE(
                COALESCE(contributing_factor_vehicle_2, 'UNKNOWN')
                , '\s+', ' ')
            )
        )                                                               AS contributing_factor_vehicle_2,

    CAST(
        CONCAT(
            CAST(
                CAST(crash_date AS DATE) AS VARCHAR
                ), ' ', crash_time
              ) AS TIMESTAMP
        )                                                               AS crash_timestamp,

    ingested_at                                                         AS ingested_at,
    NULLIF(latitude, 0)                                                 AS latitude,
    NULLIF(longitude, 0)                                                AS longitude,
    COALESCE(number_of_cyclist_injured, 0)                              AS number_of_cyclist_injured,
    COALESCE(number_of_cyclist_killed, 0)                               AS number_of_cyclist_killed,
    COALESCE(number_of_motorist_injured, 0)                             AS number_of_motorist_injured,
    COALESCE(number_of_motorist_killed, 0)                              AS number_of_motorist_killed,
    COALESCE(number_of_pedestrians_injured, 0)                          AS number_of_pedestrians_injured,
    COALESCE(number_of_pedestrians_killed, 0)                           AS number_of_pedestrians_killed,
    COALESCE(number_of_persons_injured, 0)                              AS number_of_persons_injured,
    COALESCE(number_of_persons_killed, 0)                               AS number_of_persons_killed,

    UPPER(
        TRIM(
            REGEXP_REPLACE(
                COALESCE(vehicle_type_code_1, 'UNKNOWN')
            , '\s+', ' ')
            )
        )                                                               AS vehicle_type_code_1,

    UPPER(
        TRIM(
            REGEXP_REPLACE(
                COALESCE(vehicle_type_code_2, 'UNKNOWN')
                , '\s+', ' ')
            )
        )                                                               AS vehicle_type_code_2,

    COALESCE(zip_code, 'UNKNOWN')                                       AS zip_code
FROM stg_mvc_crashes
WHERE rn = 1