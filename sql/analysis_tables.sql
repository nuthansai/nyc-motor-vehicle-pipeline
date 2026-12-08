-- 1. Crash rate by weather condition and hour of day: crashes per weather-hour for each condition (dry, rain, snow, and so on), split by hour of day. Comparing rain vs dry at the same hour of day removes rush hour as a confound.


WITH hourly_weather_crash_counts  AS(
SELECT 
	dt.hour_of_day,
	dw.weather_condition,
	COUNT(dc.collision_id) AS total_crashes,
	COUNT(DISTINCT dw.weather_hour_sk) AS total_weather_hours
FROM MART.DIM_CRASHES dc
JOIN MART.fct_crashes_weather fc USING(crash_sk)
JOIN MART.dim_timestamp dt USING(timestamp_sk)
JOIN MART.dim_weather_hour dw USING(weather_hour_sk)
GROUP BY 1, 2
)

SELECT
	*,
	ROUND(total_crashes::NUMERIC/total_weather_hours,4)
FROM hourly_weather_crash_counts;

-- 2.Crash rate by precipitation intensity: crashes per weather-hour across bands of precipitation (none, light, moderate, heavy). It shows whether risk rises steadily with intensity or jumps at a threshold.
WITH crashes_by_precipitation_category AS(
SELECT
	dw.precipitation_category,
	COUNT(dc.collision_id) AS total_crashes,
	COUNT(DISTINCT dw.weather_hour_sk) AS total_weather_hours
FROM MART.DIM_CRASHES dc
JOIN MART.fct_crashes_weather fc USING(crash_sk)
JOIN MART.dim_timestamp dt USING(timestamp_sk)
JOIN MART.dim_weather_hour dw USING(weather_hour_sk)
GROUP BY 1
)

SELECT
	*,
	ROUND(total_crashes::NUMERIC/total_weather_hours,4) AS crashes_per_weather_hour
FROM crashes_by_precipitation_category;

-- 3.Weather transitions: crash rate in the first hours after rain or snow begins, compared with later hours of the same event. This tests the idea that sudden changes catch drivers off guard.

WITH weather_transition_counts  AS(
SELECT
	dw.precipitation_label,
	COUNT(dc.collision_id) AS total_crashes,
	COUNT(DISTINCT dw.weather_hour_sk) AS total_weather_hours
FROM MART.DIM_CRASHES dc
JOIN MART.fct_crashes_weather fc USING(crash_sk)
JOIN MART.dim_timestamp dt USING(timestamp_sk)
JOIN MART.dim_weather_hour dw USING(weather_hour_sk)
GROUP BY 1
)

SELECT
	*,
	ROUND(total_crashes::NUMERIC/total_weather_hours,4) AS crashes_per_weather_hour
FROM weather_transition_counts;

-- 4.Temperature near freezing: crash rate by temperature band, with a close look at the band around 0°C, combined with precipitation.

WITH crashes_by_temp_and_precip AS(
SELECT
	dw.temperature_category,
	dw.precipitation_category,
	COUNT(dc.collision_id) AS total_crashes,
	COUNT(DISTINCT dw.weather_hour_sk) AS total_weather_hours
FROM MART.DIM_CRASHES dc
JOIN MART.fct_crashes_weather fc USING(crash_sk)
JOIN MART.dim_timestamp dt USING(timestamp_sk)
JOIN MART.dim_weather_hour dw USING(weather_hour_sk)
GROUP BY 1,2
)

SELECT
	*,
	ROUND(total_crashes::NUMERIC/total_weather_hours,4) AS crashes_per_weather_hour
FROM crashes_by_temp_and_precip;

-- 5.Contributing factors by weather condition: which contributing factors rise in which conditions (for example, factors related to slippery roads vs driver inattention). This links the weather data to the reasons officers recorded.

WITH crashes_by_temp_and_precip1 AS(
SELECT
	dw.weather_condition,
	dc.contributing_factor_vehicle_1,
	COUNT(dc.collision_id) AS factor_crash_count
FROM MART.DIM_CRASHES dc
JOIN MART.fct_crashes_weather fc USING(crash_sk)
JOIN MART.dim_timestamp dt USING(timestamp_sk)
JOIN MART.dim_weather_hour dw USING(weather_hour_sk)
WHERE contributing_factor_vehicle_1 NOT IN ('NO CRASH', 'UNKNOWN')
GROUP BY 1,2
),

pct_share_in_condition  AS (
SELECT
	weather_condition,
	contributing_factor_vehicle_1,
	factor_crash_count,
	SUM(factor_crash_count) OVER (PARTITION BY weather_condition)AS total_condition_crashes 
FROM crashes_by_temp_and_precip1
)


SELECT
	*,
	ROUND((factor_crash_count::NUMERIC/total_condition_crashes)*100 ,2) AS crashes_per_weather_hour
FROM pct_share_in_condition ;

-- 6.Severity by weather: injury-or-fatal collision rate by weather condition, with counts shown beside the percentages.

WITH severity_by_weather AS (
    SELECT
        dw.weather_condition,
        COUNT(dc.collision_id) AS total_crashes,
        COUNT(
            CASE
                WHEN (fc.number_of_persons_injured + fc.number_of_persons_killed) > 0
                THEN dc.collision_id
            END
        ) AS injury_or_fatal_crashes
    FROM mart.dim_crashes dc
    JOIN mart.fct_crashes_weather fc USING (crash_sk)
    JOIN mart.dim_weather_hour dw USING (weather_hour_sk)
    WHERE dc.collision_id IS NOT NULL
    GROUP BY 1
)

SELECT
    weather_condition,
    total_crashes,
    injury_or_fatal_crashes,
    ROUND((injury_or_fatal_crashes::NUMERIC / total_crashes) * 100, 2) AS injury_or_fatal_rate_pct
FROM severity_by_weather;

-- 7.Who gets hurt: if the injury and death fields are split by pedestrians, cyclists, and motorists, show how that mix changes with weather.

WITH victim_counts_by_weather AS (
    SELECT
        dw.weather_condition,
        SUM(fc.number_of_pedestrians_injured + fc.number_of_pedestrians_killed) AS pedestrians_harmed,
        SUM(fc.number_of_cyclist_injured + fc.number_of_cyclist_killed)         AS cyclists_harmed,
        SUM(fc.number_of_motorist_injured + fc.number_of_motorist_killed)       AS motorists_harmed,
        SUM(
            fc.number_of_pedestrians_injured + fc.number_of_pedestrians_killed +
            fc.number_of_cyclist_injured + fc.number_of_cyclist_killed +
            fc.number_of_motorist_injured + fc.number_of_motorist_killed
        )                                                                       AS total_victims
    FROM mart.fct_crashes_weather fc
    JOIN mart.dim_weather_hour dw USING (weather_hour_sk)
    WHERE fc.is_crash_hour = TRUE
    GROUP BY 1
)

SELECT
    weather_condition,
    pedestrians_harmed,
    cyclists_harmed,
    motorists_harmed,
    total_victims,
    ROUND((pedestrians_harmed::NUMERIC / NULLIF(total_victims, 0)) * 100, 2) AS pedestrians_pct,
    ROUND((cyclists_harmed::NUMERIC / NULLIF(total_victims, 0)) * 100, 2)    AS cyclists_pct,
    ROUND((motorists_harmed::NUMERIC / NULLIF(total_victims, 0)) * 100, 2)   AS motorists_pct
FROM victim_counts_by_weather;

-- 8.By borough: how the weather effect differs across boroughs, with the caveat that one city-wide weather point makes every borough share the same weather.

WITH borough_weather_counts AS (
    SELECT
        dw.borough,
        dw.weather_condition,
        COUNT(dc.collision_id)             AS total_crashes,
        COUNT(DISTINCT dw.weather_hour_sk) AS total_weather_hours
    FROM mart.dim_crashes dc
    JOIN mart.fct_crashes_weather fc USING (crash_sk)
    JOIN mart.dim_weather_hour dw USING (weather_hour_sk)
    GROUP BY 1, 2
)

SELECT
    borough,
    weather_condition,
    total_crashes,
    total_weather_hours,
    ROUND(total_crashes::NUMERIC / total_weather_hours, 4) AS crashes_per_weather_hour
FROM borough_weather_counts
ORDER BY borough, weather_condition;
