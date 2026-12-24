# NYC Motor Vehicle Collisions + Weather Pipeline

An end-to-end data engineering pipeline that ingests NYC Motor Vehicle Collisions (NYC Open Data / Socrata) and Open-Meteo historical hourly weather data into a 4-layer data warehouse (`raw` → `stg` → `int` → `mart`) to analyze how weather conditions, precipitation intensity, weather transitions, and near-freezing temperatures affect crash risk, severity, and contributing factors across all five NYC boroughs.

**Status:** Phase 1 (local PostgreSQL prototype) is complete, and Phase 2 cloud infrastructure & ingestion (Terraform, Kestra, `dlt`, AWS S3, AWS Glue, Amazon Athena) are live with backfilled raw data in S3. Next: migrating `dbt` transformations (`stg` → `int` → `mart`) to Athena and building Amazon QuickSight dashboards.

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

- **Phase 1 (Local Prototype):** 2-month window (`2025-10-01` to `2025-11-30`) extracted via Python into Dockerized PostgreSQL (`raw`) and transformed using `dbt-postgres`.
- **Phase 2 (Cloud Production):** 1-year window (`2025-09-01` to `2026-08-31`) provisioned with Terraform, orchestrated via Kestra (`dlt[s3]` + Parquet), stored in Amazon S3, cataloged in AWS Glue, queried via Amazon Athena, and visualized in Amazon QuickSight.

```text
NYC Open Data / Open-Meteo ──> Kestra + dlt ──> Amazon S3 (`raw` Parquet) ──> AWS Glue / Athena ──> dbt (`stg` → `int` → `mart`) ──> QuickSight
```

---

## Key Features & Tech Stack

- **5-Borough & DST Handling:** Captures localized borough weather microclimates (`temperature_2m`, `dew_point_2m`, `snow_depth`, `snowfall`, `precipitation`, `wind_gusts_10m`, `weather_code`) and deduplicates the Daylight Saving Time fall-back hour (`2025-11-02`) from `7,320` to `7,315` unique borough-hours.
- **Idempotent Cloud Ingestion & Backfills:** Uses Kestra's `Schedule` trigger (`0 0 1 * *`) and native Backfill UI to load monthly S3 Parquet partitions via `dlt`, paired with downstream `dbt` deduplication on `collision_id` and `(borough, hourly_time)`.
- **Infrastructure as Code:** Provisions S3 storage, IAM roles/policies, an Athena workgroup (1 GB scan safety limit), and explicit Parquet Glue Catalog tables via Terraform.
- **Rate-Ready Joined Spine:** Uses `int_weather_hourly_nyc` as the left table in a `LEFT JOIN` to preserve zero-crash hours as accurate denominators for crash-rate metrics.
- **Tech Stack:**
  - **Cloud Production:** Terraform, Kestra (`v2.0-slim`, Docker Compose), `dlt[s3]` (`pyarrow`), AWS S3, AWS Glue, Amazon Athena, `dbt-athena`, Amazon QuickSight.
  - **Local Prototype:** Python 3.13 (`uv`, `pandas`, `SQLAlchemy`, `psycopg`), Docker Compose (PostgreSQL 17, pgAdmin), `dbt-postgres` (`dbt-utils`).

---

## Repository Structure

```text
nyc-motor-vehicle-pipeline/
├── docker-compose.yaml                   # Local Docker Compose setup (Kestra, Postgres, pgAdmin)
├── pyproject.toml                        # Python project dependencies (uv)
├── uv.lock                               # Locked dependency versions
├── decisions.md                          # Architecture & modeling decision log
├── dashboard/
|   ├── dashboard-questions.txt           # Target analytical & BI questions
|   └── NYC Collisions Dashboard.pdf              
├── terraform/                            # AWS IaC (S3, IAM, Athena workgroup, Glue tables)
│   ├── main.tf
│   ├── variables.tf
│   └── glue.tf
├── kestra/                               # Kestra orchestration flows (dlt S3 ingestion & backfills)
├── sql/
│   ├── create_tables.sql                 # Initial local raw schema & table DDL
│   └── analysis_tables.sql               # Analytical queries on the mart layer
├── src/
│   └── nyc_motor_vehicle_pipeline/       # Local Phase 1 Python extractors, flatteners & loader
└── dbt/
    └── nyc_motor_vehicle_pipeline/       # dbt project
        ├── models/
        │   ├── source.yml                # raw sources
        │   ├── _models.yml               # tests & mart contracts
        │   ├── staging/                  # Source-cleaned & deduplicated views (stg_*)
        │   ├── intermediate/             # Timezone-aligned, DST-deduplicated & joined models (int_*)
        │   └── marts/                    # Star schema (dim_*, fct_*)
        ├── macros/                       # generate_schema_name override
        ├── seeds/                        # Static lookup CSVs (vehicle types, WMO weather codes)
        ├── dbt_project.yml
        └── packages.yml
```

---

## Setup & Execution

### Phase 2: Cloud Pipeline (Terraform + Kestra + S3/Athena)

1. **Provision AWS Infrastructure:**
   Create a git-ignored `terraform.tfvars` file with `s3_bucket_name = "<your-bucket-name>"`, then run:
   ```bash
   terraform init
   terraform apply
   ```
   This creates the S3 bucket, IAM roles/policies, Athena workgroup (`nyc-athena-workgroup`), and Glue Catalog tables (`nyc_motor_vehicle_pipeline_db.nyc_traffic_data.mvc`, `nyc_motor_vehicle_pipeline_db.nyc_traffic_data.weather`).

2. **Start Kestra & Configure Secrets:**
   - Create `.env` (`KESTRA_USER`, `KESTRA_PASSWORD`) and `.env_encoded` (base64-encoded `SECRET_MVC_APP_TOKEN`, `SECRET_AWS_ACCESS_KEY_ID`, `SECRET_AWS_SECRET_ACCESS_KEY`, `SECRET_S3_BUCKET_URL`, `DBT_LOCAL_PATH`, `S3_BUCKET_NAME`).
   - Region: set `ap-south-1` in the flow's `env` for both the dlt and dbt tasks
   - Kestra config: `volume-enabled: true` under `kestra.plugins.configurations` in `docker-compose.yml`
   - Start Kestra via `docker compose up -d` and open `http://localhost:8080`.
   - Run or backfill the monthly `dlt_load` flow (`nyc-motor-vehicle-pipeline`) to ingest Parquet files into `s3://<bucket>/raw/nyc_traffic_data/`.

### Phase 1: Local Prototype (PostgreSQL + dbt)

1. **Configure Environment:**
   Create `.env` (`DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD`, `DB_NAME`, `PGADMIN_EMAIL`, `PGADMIN_PASSWORD`, `MVC_APP_TOKEN`) and an empty `data/` directory.
2. **Start Services & Ingest:**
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

---

## Warehouse Layers & Data Modeling

- **`raw` Layer:** Append-only source-aligned tables (`mvc` keyed on `collision_id`; `weather` keyed on `(borough, hourly_time)`), stored as Parquet in S3 (`raw/nyc_traffic_data/`) and cataloged in AWS Glue with an `ingested_at` audit timestamp.
- **`stg` Layer:** Deduplicates raw records by `ingested_at DESC`, standardizes crash timestamps to `America/New_York` and weather timestamps to `UTC`, embeds measurement units in column names, and converts invalid `(0, 0)` coordinates to `NULL`.
- **`int` Layer:**
  - `int_crashes_seed_joined` (`ephemeral`): Enriches crashes with standardized vehicle types and categories.
  - `int_weather_hourly_nyc` (`view`): Converts naive `UTC` timestamps to `America/New_York`, maps WMO weather codes, and deduplicates the November 2 DST fall-back hour (`7,320` → `7,315` rows).
  - `int_crashes_weather_joined`: Left-joins crashes onto the hourly weather spine with one-to-many expansion, `is_crash_hour` flagging, and type-aware `COALESCE` defaults.
- **`mart` Layer:** 4-table star schema (`dim_timestamp`, `dim_weather_hour`, `dim_crashes`, `fct_crashes_weather`) with MD5 surrogate keys, derived weather/temperature/transition buckets, enforced model contracts, and referential integrity tests.

---

## Dashboard

The Amazon QuickSight dashboard answers the 8 questions in [`dashboard-questions.txt`](dashboard-questions.txt), with one main analysis per question, built on `mart` data queried through Athena. The AWS resources, including the QuickSight account, were destroyed after the export, so the dashboards are saved as a PDF: [`dashboard/NYC Collisions Dashboard.pdf`](dashboard/NYC%20Collisions%20Dashboard.pdf).

| # | Question | Visual |
|---|----------|--------|
| 1 | Crash rate by weather condition and hour of day | Heatmap |
| 2 | Crash rate by precipitation intensity | Bar chart |
| 3 | Weather transitions (rain onset vs sustained rain) | Bar chart |
| 4 | Temperature near freezing, with precipitation | Heatmap |
| 5 | Contributing factors by weather condition | 100% stacked bar |
| 6 | Severity: injury or fatal crash rate by weather | Bar chart |
| 7 | Who gets hurt: pedestrians, cyclists, motorists | 100% stacked bar |
| 8 | Crash rate by borough and weather condition | Clustered bar |

Crash rate is crashes per weather hour. Each PDF page has a short explanation of what the chart shows and what it found.

## Data Quality and Analytics 

- **Testing:** Enforces `unique`, `not_null`, `accepted_values` (NYC boroughs), composite uniqueness checks (`dbt_utils.unique_combination_of_columns`), and `relationships` tests (`warn` severity) between the fact and dimension tables via `dbt test`.
- **Analytical Scope:** Supports dashboards analyzing crash rates by weather condition and hour of day, precipitation intensity bands, weather transitions, near-freezing (`0°C`) risk, contributing factors, severity, victim breakdown, and borough-level differences.
- **Current Progress:**
  - [x] API exploration, schema validation, and local PostgreSQL setup
  - [x] Phase 1 Python extraction, flattening, and `raw` ingestion (`2025-10-01` to `2025-11-30`)
  - [x] Phase 1 `dbt` staging, intermediate, and mart models, seeds, contracts, and tests
  - [x] Phase 2 Terraform infrastructure (S3, IAM, Athena workgroup, Glue Catalog tables)
  - [x] Phase 2 Kestra + `dlt[s3]` monthly ingestion & backfills to S3 Parquet (`raw`)
  - [x] Fix `crash_time` (`text`) + Socrata pagination in Kestra `dlt` flow and re-run `mvc` backfill
  - [x] Migrate `dbt` models (`stg` → `int` → `mart`) to `dbt-athena` and orchestrate in Kestra
  - [x] Build analytical dashboards in Amazon QuickSight
- **Data Sources:** [NYC Open Data – Motor Vehicle Collisions (`h9gi-nx95`)](https://cityofnewyork.us) and [Open-Meteo Historical Weather API](https://open-meteo.com).
