# Job Postings Warehouse on Databricks (v2)

![dbt + Databricks pipeline](img/dbt_pipeline.png)

A **dbt** project on **Databricks** that turns 843,097 raw tech job postings and 3.3M job–skill rows into a tested **star schema**. It tracks how each job changes over time with **snapshots**, and it answers questions like *"which skills do Data Engineer jobs ask for most?"*

> **Note:** This is **v2**. **[v1 (dbt-duckdb-pipeline)](https://github.com/BachNguyen-111/dbt-duckdb-pipeline)** built the same dataset into a single DuckDB file with one staging view and 3 summary tables, and ran it with GitHub Actions. v2 moves the pipeline to the cloud on Databricks and redesigns it as a layered warehouse: staging → intermediate → star-schema marts, with incremental loads, history tracking and a much deeper test suite.

📖 **[Browse the dbt docs](https://bachnguyen-111.github.io/dbt-databricks-pipeline/)**: every model, column, test and the lineage graph.

## Skills & Features Demonstrated

| Feature | What I Built | Where to Look |
| :--- | :--- | :--- |
| **Cloud EL** | A Databricks notebook that downloads the Parquet files into a Unity Catalog Volume and lands them as untouched bronze tables in `raw.jobs` | [`scripts/load_raw.py`](scripts/load_raw.py) |
| **Layered modeling** | Staging (clean) → intermediate (re-grain) → marts (serve), each in its own schema | [`analytics/models/`](analytics/models/) |
| **Star schema** | `fct_job_postings` + `dim_company`, `dim_skill`, and a `bridge_job_skills` table for the many-to-many job ↔ skill link | [`models/marts/`](analytics/models/marts/) |
| **Incremental loads** | `fct_job_postings` merges on `job_id`: new jobs insert, re-scraped jobs update in place | [`fct_job_postings.sql`](analytics/models/marts/fct_job_postings.sql) |
| **Snapshots (SCD Type 2)** | `job_postings_snapshot` keeps a version of a job every time one of 13 watched columns changes. A one-off backfill script rebuilt a year of history from past scrapes. | [`snapshots/`](analytics/snapshots/) · [`backfill script`](scripts/backfill_job_postings_snapshot.sql) |
| **Macros & Jinja** | `parse_salary` turns text like `100K–186K a year` into numbers (handles K / M / B), `slugify` generates column names, `generate_schema_name` gives clean schema names | [`analytics/macros/`](analytics/macros/) |
| **Seeds** | A 1,422-row skill taxonomy (category, subcategory) kept in git and joined into `dim_skill` | [`seeds/skill_categories.csv`](analytics/seeds/skill_categories.csv) |
| **Testing** | 19 tests: built-in (`unique`, `not_null`, `relationships`, `accepted_values`), a custom generic test (`non_negative`), a singular test (`assert_salaries_sane`) and a unit test for the salary parser | [`tests/`](analytics/tests/) · [`staging.yml`](analytics/models/staging/staging.yml) · [`marts.yml`](analytics/models/marts/marts.yml) |
| **Environment separation** | Separate `dev` and `prod` catalogs in Unity Catalog; both read the same shared `raw` catalog, which only the load notebook writes to | [`dbt_project.yml`](analytics/dbt_project.yml) |
| **Documentation** | Every model and column described in YAML; `persist_docs` writes the descriptions into Databricks as table and column comments | [`*.yml`](analytics/models/) |
| **Hosted dbt Docs** | Data catalog and interactive lineage graph, generated with `dbt docs generate` and hosted on GitHub Pages | [Live Docs Site](https://bachnguyen-111.github.io/dbt-databricks-pipeline/) |
| **Dynamic analyses** | `in_demand_skills` ranks skills by demand, optionally filtered by role with `--vars` | [`analyses/`](analytics/analyses/) |

## Pipeline Overview

**1. Extract & load:** [`load_raw.py`](scripts/load_raw.py) runs in Databricks. It downloads 12 monthly Parquet files and 1 skills file from the dataset's GitHub Release into a Volume, then lands them as `raw.jobs.raw_job_postings` and `raw.jobs.raw_job_skills`. It doesn't change any values, and it's safe to rerun.

**2. Transform:** dbt builds the models below into the `dev` or `prod` catalog.

| Layer | Model | Materialization | What it does |
| :--- | :--- | :--- | :--- |
| Staging | `stg_job_postings` | View | One row per posting per scrape day (691,950 rows). Drops scraper errors, parses salary min/max/avg, pay period and currency, and turns benefits into boolean flags. |
| Staging | `stg_job_skills` | View | One row per job–skill pair, trimmed. |
| Staging | `stg_job_postings_current` | Ephemeral | Latest version of each job as of a date (`--vars as_of`). Feeds the snapshot. |
| Intermediate | `int_skill_observations` | View | Re-grains 3.3M job–skill rows into one row per skill with a demand count. |
| Marts | `fct_job_postings` | Incremental table | One row per job (491,140), latest scrape wins. |
| Marts | `dim_company` | Table | One row per company (65,970) with posting count and average yearly USD salary. |
| Marts | `dim_skill` | Table | Seed taxonomy + observed demand per skill. |
| Marts | `bridge_job_skills` | Table | Links jobs to skills, limited to jobs that exist in the fact table. |
| Snapshot | `job_postings_snapshot` | Snapshot | Full change history of every job. |

### Design decisions
* **Salary is only averaged in like units.** Postings use 100+ different currency markers and 5 pay periods, so `dim_company.avg_salary_year` only averages USD yearly salaries. Other rows stay in the fact table but aren't mixed into that average.
* **Currency assumption is documented.** A salary with no currency marker is treated as USD. This is written in the column description, not hidden.
* **The incremental filter re-reads the last day (`>=`).** Re-reading the latest `search_date` is safe because the merge updates instead of duplicating, and it means a second scrape on the same day is never skipped.
* **The snapshot reads an ephemeral "current" model.** dbt snapshots compare one row per key, so `stg_job_postings_current` picks each job's latest scrape first. The backfill script uses the same 13 columns, so the history it rebuilt matches what `dbt snapshot` would have recorded.
* **Some tests warn instead of fail.** `assert_salaries_sane` (USD yearly salaries ≥ $1M) and `accepted_values` on schedule type flag real oddities in scraped data, like `800K–1M a year` or `Full-time and Part-time`, without blocking the build.

## v1 → v2

| | v1 | v2 |
| :--- | :--- | :--- |
| Platform | DuckDB (local file) | Databricks + Unity Catalog (cloud) |
| Loading | DuckDB reads the Parquet files in place | Notebook lands bronze tables in a `raw` catalog |
| Models | 1 staging view + 3 summary tables | Staging → intermediate → star schema (fact, 2 dims, bridge) |
| Loads | Full rebuild every run | Incremental merge on the fact table |
| History | None | SCD Type 2 snapshot + backfill |
| Tests | `not_null`, `unique` | 19 tests: generic, custom generic, singular, unit |
| Reusable logic | — | Macros, seeds, `dbt_utils` package |
| Automation | GitHub Actions (on push + weekly) | Run manually for now (see *What's next*) |

## Running It

You need [uv](https://docs.astral.sh/uv/) and a Databricks workspace with a SQL warehouse and Unity Catalog.

```bash
# 1. Load the raw data: import scripts/load_raw.py into Databricks as a notebook and Run all

# 2. Restore the Python environment (installs dbt)
uv sync

# 3. Point dbt at your workspace: add a `databricks` profile to ~/.dbt/profiles.yml
#    with your host, http_path, token and catalog (dev)

# 4. Install packages, then build and test everything
cd analytics
uv run dbt deps
uv run dbt build

# 5. (Once) rebuild past history: run scripts/backfill_job_postings_snapshot.sql
#    in the Databricks SQL editor, then record changes from here on:
uv run dbt snapshot

# 6. Try the analysis: top skills for one role
uv run dbt compile --select in_demand_skills --vars '{job_title: "Data Engineer"}'
```

## What's next
* Schedule `load_raw.py` → `dbt build` → `dbt snapshot` as a nightly **Databricks Job**.
* Add **CI** that builds and tests changed models on every pull request, as v1 did with GitHub Actions.
* Run prod with a **service principal** instead of a personal token.
* Add a dashboard on top of the marts.

## Acknowledgements

The dataset comes from Luke Barousse's [dbt Analytics Engineering course](https://github.com/lukebarousse/dbt_Analytics_Engineering_Course).
