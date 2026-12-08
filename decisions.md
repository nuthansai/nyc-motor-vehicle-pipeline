# Decisions Log

One entry per decision. Add the reason where one is marked `_add_`.

## 2026-11-16: Scope is collisions + weather only

- **Decision:** Use NYC Motor Vehicle Collisions (Socrata) and Open-Meteo historical weather only.
- **Considered and left out:** Traffic volume, road infrastructure, potholes.
- **Why:** _add_

## 2026-11-17: Build locally on Postgres first

- **Decision:** Build and test a small pipeline locally on Postgres, then move to AWS for the larger dataset.
- **Why:** Validate ingestion, joins, and transformations locally before running at scale on AWS.

## 2026-11-17: dlt is not used in the local build

- **Decision:** The local pipeline uses plain Python for extraction and loading; `dlt` is used in the main AWS pipeline.
- **Why:** Design the raw tables manually first to practice data modeling.

## 2026-11-17: 4-layer data architecture (`raw` → `stg` → `int` → `mart`)

- **Decision:** Structure the warehouse into four distinct layers:
              - **Warehouse layers:** `raw` → `stg` → `int` → `mart`

- **Why:** Writing the transformations in plain SQL first builds a clear understanding of the logic before wrapping them in `dbt`, and keeping identical 4-layer schemas across Postgres and S3 makes the cloud migration 1-to-1.

## 2026-11-22: Dashboard questions are set

- **Decision:** The season-wise and month-wise question lists are finalized for now (see `dashboard-questions.txt`). Weather conditions are derived from hourly weather parameters.
- **Why:** _add_

## 2026-11-22: Dashboard tool is Amazon QuickSight

- **Decision:** Build dashboards in Amazon QuickSight.
- **Why:** The 30-day free trial provides enough time to build and deploy the dashboards.

## 2026-11-22: Storage and query layer is S3 + Athena

- **Decision:** Store all four data layers (`raw`, `stg`, `int`, `mart`) in Amazon S3 and query them via Amazon Athena.
- **Why:** _add_

## 2026-11-22: Date range

- **Decision:**
  - **Main pipeline (1 year):** `2025-09-01` to `2026-08-31`
  - **Local prototype (2 months):** `2025-10-01` to `2025-11-30` (Oct–Nov 2025)
- **Why:** _add_

## 2026-11-22: Weather granularity is hourly

- **Decision:** Pull weather data at hourly resolution.
- **Why:** Hourly and daily were the only available options, and crash timestamps require hourly precision.

## 2026-11-22: Monthly ingestion with Kestra

- **Decision:** Kestra orchestrates monthly ingestion, incrementally loading only the latest completed month per run.
- **Run day:** _add_

## 2026-11-22: Entry point is `__main__.py`

- **Decision:** Start the pipeline from `src/nyc_motor_vehicle_pipeline/__main__.py` and execute via `uv run python -m nyc_motor_vehicle_pipeline`.

## 2026-11-24: Borough coordinates and staging timezone

- **Decision (Coordinates):** Pull hourly weather for all five NYC borough points rather than a single city-wide coordinate.

  | Borough | Latitude | Longitude |
  | :--- | :---: | :---: |
  | Manhattan | 40.7831 | -73.9712 |
  | Brooklyn | 40.6782 | -73.9442 |
  | Queens | 40.7282 | -73.7949 |
  | The Bronx | 40.8448 | -73.8648 |
  | Staten Island | 40.5795 | -74.1502 |

- **Why:** A test on `2023-09-29` (hourly, GMT) confirmed that temperature, precipitation, wind gusts, and weather codes vary across the five borough grid cells.

- **Decision (Timezone):** Keep NYC crashes in `America/New_York` at staging; keep Open-Meteo weather in `UTC` at staging, then convert weather to `America/New_York` (DST-aware) in the intermediate layer before joining.
- **Why:** UTC provides unambiguous hourly timestamps without Daylight Saving Time (DST) jumps. Per Open-Meteo documentation, requesting a named timezone applies a single fixed offset across the entire date range and ignores DST transitions, which would mislabel hours. Converting both sources to UTC in staging ensures collision and weather timestamps share a single consistent reference.

## 2026-11-26: ELT paradigm with 2 flattened tables in `raw`

- **Decision:** Follow an ELT approach with exactly 2 flattened source-aligned tables in the `raw` layer (`raw.mvc_crashes` and `raw.weather_hourly`), deferring star-schema splitting and transformations to `stg`, `int`, and `mart`.
- **Why:** Keeps raw ingestion decoupled from business modeling, mirrors how `dlt` lands one flattened table per API resource in S3/Athena later, and keeps source data unmodified for auditing.

## 2026-11-26: Primary keys and ingestion metadata in `raw`

- **Decision:**
  - **`raw.mvc_crashes`:** Use `collision_id` as the natural primary key.
  - **`raw.weather_hourly`:** Manually add a `borough` column during Python flattening (mapped by coordinate request order to uppercase Socrata names: `MANHATTAN`, `BROOKLYN`, `QUEENS`, `BRONX`, `STATEN ISLAND`) and use `(borough, time_utc)` as a composite primary key.
  - **Audit column:** Add `_ingested_at` to both `raw` tables.
- **Why:** Open-Meteo multi-coordinate responses omit `location_id` on the first element (`index 0`) and return `1–4` on the rest without borough names. Adding `borough` explicitly and enforcing `PRIMARY KEY (borough, time_utc)` guarantees grain uniqueness (`1 row per borough per UTC hour`) and supports idempotent upserts alongside `collision_id`.

## 2026-11-26: Weather code lookup table

- **Decision:** Create a separate static lookup/seed table mapping WMO `weather_code` integers to human-readable descriptions and grouped weather condition categories (e.g., `Clear`, `Fog`, `Rain`, `Snow`).
- **Why:** Keeps `raw.weather_hourly` raw while providing clean, human-readable weather labels and condition buckets for downstream analytics and QuickSight dashboards.

## 2026-12-01: Invalid coordinates (`0, 0`) converted to `NULL` in staging

- **Decision:** Convert `0` (and out-of-bounds) `latitude` and `longitude` values in `raw_mvc` to `NULL` in `stg_mvc_crashes`, while retaining the crash record.
- **Why:** Profiling confirmed all out-of-bounds NYC coordinates were `(0, 0)` ("Null Island") representing missing GPS readings. Nulling only the coordinates preserves accurate crash counts and borough/weather joins without skewing spatial metrics.

## 2026-12-01: Keep `zip_code` and `collision_id` as string types (`TEXT`/`VARCHAR`)

- **Decision:** Retain `collision_id` and `zip_code` as cleaned string types in `stg_mvc_crashes` rather than casting to integers.
- **Why:** Profiling showed `collision_id` values are 32-character hex hashes, and `zip_code` is a categorical identifier that can contain leading zeros or non-numeric entries.

## 2026-12-01: Scope `stg_mvc_crashes` to 20 core columns (vehicle slots `1` and `2` only)

- **Decision:** Include 20 core columns in `stg_mvc_crashes`—retaining `vehicle_type_code` and `contributing_factor_vehicle` for slots `1` and `2` while dropping slots `3`–`5`, raw street columns, and unused metadata.
- **Why:** Slots `1` and `2` capture the primary and secondary vehicles involved in collisions without carrying sparse long-tail columns (`3`–`5`) or unnecessary text fields downstream.

## 2026-12-01: Embed measurement units in `stg_weather_hourly` column names

- **Decision:** Rename weather metric columns in `stg_weather_hourly` to include their units directly (`temperature_2m_c`, `precipitation_mm`, `rain_mm`, `snowfall_cm`, `wind_gusts_10m_kmh`) and drop the redundant `hourly_units` columns and `utc_offset_seconds`.
- **Why:** Avoids repeating static unit strings across thousands of rows or creating an unnecessary units lookup join, while keeping metrics self-documenting for downstream analytics and QuickSight.

## 2026-12-01: Retain `ingested_at` through `stg` and drop in `int`/`mart`

- **Decision:** Carry the source `ingested_at` timestamp from `raw` into `stg` unchanged, then exclude it from `int` and `mart` models.
- **Why:** Preserves extraction lineage and freshness auditing at the staging layer while keeping downstream analytical and BI tables free of internal pipeline metadata.

## 2026-12-02: Combine `crash_date` and `crash_time` into `crash_timestamp` in `stg_mvc_crashes`

- **Decision:** Combine `crash_date` and `crash_time` into a single `crash_timestamp` column (`America/New_York` local time) in `stg_mvc_crashes`, while optionally retaining `crash_date` as a separate `DATE` column.
- **Why:** Isolates date/time parsing in staging and prepares a clean timestamp for hourly truncation and weather joins in `int`.

## 2026-12-02: Rename `hourly_time` to `hourly_time_utc` in `stg_weather_hourly`

- **Decision:** Rename `hourly_time` to `hourly_time_utc` (typed as UTC) in `stg_weather_hourly`, keeping all weather metric `NULL`s intact without `COALESCE`.
- **Why:** Makes both the hourly granularity and UTC timezone explicit in the column name, while preserving `NULL`s so missing readings are never confused with `0°C` or `0` (clear sky).

## 2026-12-02: Basic string hygiene in `stg`; defer vehicle type mapping to a seed lookup in `int`

- **Decision:** Apply `UPPER(TRIM(REGEXP_REPLACE(..., '\s+', ' ', 'g')))` for whitespace/casing cleanup in `stg_mvc_crashes`, and defer standardization of 20+ inconsistent `vehicle_type_code` variants (e.g., `TRAC`, `TOW-TRUCK`, `TOW TRUCK`) to a `dbt` seed lookup CSV joined in `int`.
- **Why:** Keeps `stg` aligned with cleaned source values without extra joins, while a seed CSV makes maintaining 20+ domain mappings cleaner and easier to update than long `CASE` blocks.

## 2026-12-02: Scope `stg` dbt tests to `unique` and `not_null` only

- **Decision:** Enforce only `unique` and `not_null` dbt tests on primary keys in `stg` (`collision_id` in `stg_mvc_crashes`; `(borough, hourly_time_utc)` in `stg_weather_hourly`), deferring `relationships` tests to `int` and `mart`.
- **Why:** Crash and weather timestamps differ in granularity (minute vs. hour) and timezone (`America/New_York` vs. `UTC`) in `stg`, so referential integrity checks belong in `int` after alignment.

## 2026-12-07: Materialize `int_weather_hourly_nyc` as a `view` and `int_crashes_seed_joined` as `ephemeral`

- **Decision:** Materialize `int_weather_hourly_nyc` as a `view` and `int_crashes_seed_joined` as `ephemeral` in `dbt`.
- **Why:** `int_weather_hourly_nyc` performs lightweight timezone conversion and WMO code lookups, making a `view` zero-storage while still directly queryable for debugging; `int_crashes_seed_joined` is a single-use upstream step cleanly inlined as a CTE.

## 2026-12-07: Deduplicate DST "fall back" hour in `int_weather_hourly_nyc` via `DISTINCT ON`

- **Decision:** Convert naive `hourly_time_utc` to `America/New_York` (`AT TIME ZONE 'UTC' AT TIME ZONE 'America/New_York'`) and deduplicate on `(hourly_time_nyc, borough)` using `DISTINCT ON (hourly_time_nyc, borough) ORDER BY hourly_time_nyc, borough, hourly_time_utc`.
- **Why:** On November 2, 2025 (Daylight Saving Time end), both `05:00 UTC` and `06:00 UTC` map to `2025-11-02 01:00:00` local time, creating 5 duplicate borough rows (`7,320` → `7,315`). Deduplicating to the earliest UTC hour preserves a strict 1-row-per-borough-hour grain and prevents fan-out during joins.

## 2026-12-07: Left-join crashes onto the hourly weather spine with one-to-many expansion

- **Decision:** Use `int_weather_hourly_nyc` as the left table in `int_crashes_weather_joined`, `LEFT JOIN` onto `int_crashes_seed_joined` on `(hourly_time_nyc = crash_hour_nyc AND borough)`, exclude `NULL` boroughs, and add an `is_crash_hour` boolean flag.
- **Why:** Retaining all 7,315 borough-hours (including zero-crash hours) provides the exact weather-hour denominator needed for crash-rate calculations, while one-to-many expansion preserves row-level crash details (`collision_id`, injuries, contributing factors) for severity and factor analysis.

## 2026-12-07: Type-aware `COALESCE` in `int_crashes_weather_joined` and defer surrogate keys to `mart`

- **Decision:** On zero-crash hours created by the `LEFT JOIN`, coalesce injury/fatality counts to `0` and categorical vehicle/factor fields to `'No Crash'`, while leaving identifiers, timestamps, and coordinates (`collision_id`, `crash_timestamp`, `latitude`, `longitude`, `zip_code`) as `NULL`. Defer surrogate key generation and model contracts to the `mart` layer.
- **Why:** Filling `0` or `'No Crash'` on `collision_id` or coordinates would inflate `COUNT(DISTINCT collision_id)` and skew spatial maps, whereas keeping surrogate keys and strict contracts in `mart` cleanly separates transformation logic from final dimensional modeling.

## 2026-12-08: Build 4-table star schema in `mart` with enforced dbt contracts

- **Decision:** Model the `mart` layer as a 4-table star schema (`dim_timestamp`, `dim_weather_hour`, `dim_crashes`, `fct_crashes_weather`) filtered to `hourly_time_nyc >= '2025-10-01 00:00:00'`, using MD5 surrogate keys (`dbt_utils.generate_surrogate_key`) and `contract: enforced: true` with `primary_key`/`foreign_key` constraints in `schema.yml`.
- **Why:** Pre-computing derived weather buckets (`precipitation_category`, `precipitation_label` via 2-hour `LAG()`, `temperature_category` around `0°C`, and grouped `weather_condition`) alongside a single `'No Crash'` placeholder row in `dim_crashes` keeps `fct_crashes_weather` lean, preserves zero-crash hours as accurate rate denominators, and guarantees schema stability for QuickSight.
