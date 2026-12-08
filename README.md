# NYC Motor Vehicle Collisions + Weather Pipeline

A data engineering pipeline that ingests NYC Motor Vehicle Collisions (NYC Open Data / Socrata) and Open-Meteo historical hourly weather data into a 4-layer data warehouse (`raw` → `stg` → `int` → `mart`) to analyze how weather conditions, precipitation intensity, weather transitions, and near-freezing temperatures affect crash risk, severity, and contributing factors across all five NYC boroughs.

**Status:** Phase 2 complete — Local PostgreSQL ingestion (`raw`), `dbt` transformations (`stg` → `int` → `mart`), enforced contracts, data tests, and analytical SQL queries are implemented and verified. Next: AWS cloud migration (`dlt`, Kestra, Terraform, S3 + Athena, QuickSight).

## Contents

- [Overview & Architecture](#overview--architecture)
- [Key Features & Tech Stack](#key-features--tech-stack)
- [Repository Structure](#repository-structure)
- [Setup & Execution](#setup--execution)
- [Warehouse Layers & Data Modeling](#warehouse-layers--data-modeling)
- [Data Quality, Analytics & Roadmap](#data-quality-analytics--roadmap)

---

## Overview & Architecture

This ELT pipeline integrates NYC collision records with 5-borough historical weather observations (`MANHATTAN`, `BROOKLYN`, `QUEENS`, `BRONX`, `STATEN ISLAND`) across a 4-layer architecture (`raw` → `stg` → `int` → `mart`).

- **Phase 1 (Local Prototype):** 2-month window (`2025-10-01` to `2025-11-30`) extracted via Python into Dockerized PostgreSQL (`raw`) and transformed using `dbt`.
- **Phase 2 (Cloud Production):** Planned 1-year window (`2025-09-01` to `2026-08-31`) using Terraform, Kestra, `dlt`, Amazon S3, Amazon Athena, and Amazon QuickSight.

```text
NYC Open Data / Open-Meteo ──> PostgreSQL (`raw`) ──> dbt Views (`stg`) ──> dbt Intermediate (`int`) ──> dbt Mart (`mart`) ──> QuickSight
```

---

## Key Features & Tech Stack

- **5-Borough & DST Handling:** Captures localized borough weather microclimates and safely deduplicates the Daylight Saving Time fall-back hour (`2025-11-02`) from `7,320` to `7,315` unique borough-hours.
- **Rate-Ready Joined Spine:** Uses `int_weather_hourly_nyc` as the left table in a `LEFT JOIN` to preserve zero-crash hours as accurate denominators for crash-rate metrics.
- **Seed-Driven Standardization:** Standardizes raw vehicle codes and WMO weather integers via version-controlled CSV seeds.
- **Tech Stack:**
  - **Local Prototype:** Python (`uv`, `pandas`, `SQLAlchemy`, `psycopg`), Docker Compose (PostgreSQL 18, pgAdmin), `dbt-core` (`dbt-utils`).
  - **Cloud Production (Planned):** Terraform, Kestra, `dlt`, AWS S3 + Athena, Amazon QuickSight.

---

## Repository Structure

```text
nyc-motor-vehicle-pipeline/
├── docker-compose.yaml                   # PostgreSQL & pgAdmin local setup
├── pyproject.toml                        # Python project dependencies (uv)
├── uv.lock                               # Locked dependency versions
├── decisions.md                          # Architecture & modeling decision log
├── dashboard-questions.txt               # Target analytical & BI questions
├── sql/
│   └── create_tables.sql                 # Initial raw schema & table DDL
├── src/
│   └── nyc_motor_vehicle_pipeline/       # Python extractors & flatteners (MVC & Open-Meteo)
└── dbt/
    └── nyc_motor_vehicle_pipeline/       # dbt project, seeds, staging & intermediate models
        ├── models/
        │   ├── staging/                  # Source-cleaned views (stg_*)
        │   └── intermediate/             # Timezone-aligned, deduplicated & joined models (int_*)
        ├── seeds/                        # Static lookup CSVs (vehicle types, WMO weather codes)
        ├── dbt_project.yml
        └── packages.yml
```

---

## Setup & Execution

1. **Configure Environment:**
   Create a `.env` file at the project root with your PostgreSQL credentials (`POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB`, `DB_HOST`, `DB_PORT`, `PGADMIN_DEFAULT_EMAIL`, `PGADMIN_DEFAULT_PASSWORD`) and an optional `NYC_OPEN_DATA_APP_TOKEN`.

2. **Start Services & Ingest Raw Data:**
   ```bash
   docker compose up -d
   uv sync
   uv run python -m nyc_motor_vehicle_pipeline
   ```

3. **Run dbt Seeds, Models & Tests:**
   ```bash
   cd dbt/nyc_motor_vehicle_pipeline
   uv run dbt deps && uv run dbt seed && uv run dbt build
   ```
   *(Requires a local `profiles.yml` configured for your PostgreSQL instance.)*

---

## Warehouse Layers & Data Modeling

- **`raw` Layer:** Ingests source-aligned tables (`raw.mvc_crashes` keyed on `collision_id`; `raw.weather_hourly` keyed on `(borough, time_utc)` with `_ingested_at` audit timestamps).
- **`stg` Layer:** Standardizes crash timestamps to `America/New_York` and weather timestamps to `UTC`, embeds measurement units in column names, and converts invalid `(0, 0)` coordinates to `NULL`.
- **`int` Layer:**
  - `int_crashes_seed_joined` (`ephemeral`): Enriches crashes with standardized vehicle types and categories.
  - `int_weather_hourly_nyc` (`view`): Converts naive `UTC` timestamps to `America/New_York`, maps WMO weather codes, and deduplicates the November 2 DST fall-back hour (`7,320` → `7,315` rows).
  - `int_crashes_weather_joined`: Left-joins crashes onto the hourly weather spine with one-to-many expansion, `is_crash_hour` flagging, and type-aware `COALESCE` defaults.
- **`mart` Layer (Planned):** Dimensional and fact models (`dim_*`, `fct_*`) with surrogate keys and enforced model contracts.
- **`mart` Layer:** 4-table star schema (`dim_timestamp`, `dim_weather_hour`, `dim_crashes`, `fct_crashes_weather`) with MD5 surrogate keys, derived weather/temperature/transition buckets, enforced model contracts, and referential integrity tests.


---

## Data Quality, Analytics & Roadmap

- **Testing:** Enforces `unique`, `not_null`, `accepted_values` (5 NYC boroughs), and composite uniqueness checks (`dbt_utils.unique_combination_of_columns`) via `dbt test`.
- **Analytical Scope:** Supports dashboards analyzing crash rates by weather condition and hour of day, precipitation intensity bands, weather transitions, near-freezing (`0°C`) risk, contributing factors, severity, victim breakdown, and borough-level differences.
- **Current Progress:**
  - [x] API exploration, schema validation, and local PostgreSQL setup
  - [x] Python extraction, flattening, and `raw` ingestion (`2025-10-01` to `2025-11-30`)
  - [x] `dbt` staging (`stg`) and intermediate (`int`) models, seeds, and data tests
  - [x] `dbt` mart layer (`dim_*` and `fct_*` tables with surrogate keys, contracts, and analytical queries)
  - [ ] Cloud migration to Terraform, Kestra, `dlt`, AWS S3 + Athena, and QuickSight (`2025-09-01` to `2026-08-31`)
- **Data Sources:** [NYC Open Data – Motor Vehicle Collisions (`h9gi-nx95`)](https://cityofnewyork.us) and [Open-Meteo Historical Weather API](https://open-meteo.com).
