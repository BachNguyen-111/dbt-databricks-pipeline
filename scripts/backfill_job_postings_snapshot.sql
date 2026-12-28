-- Builds one year of history in one go.
-- The files already contain a year of repeated searches, so I can see how each ad
-- changed over time. After this, `dbt snapshot` records new changes the same way.
-- Run it once in the Databricks SQL editor.

CREATE OR REPLACE TABLE dev.snapshots.job_postings_snapshot AS
WITH deduped AS (
    -- One row per ad and day, the latest one
    SELECT *
    FROM dev.staging.stg_job_postings
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY job_id, search_date
        ORDER BY searched_at DESC
    ) = 1
),

sigged AS (
    -- Turn the 13 columns I watch into one code. Same code, nothing changed
    SELECT *,
        MD5(CONCAT_WS('||',
            COALESCE(job_title, '~'), COALESCE(company_name, '~'),
            COALESCE(job_location, '~'), COALESCE(job_schedule_type, '~'),
            COALESCE(CAST(job_work_from_home AS STRING), '~'),
            COALESCE(CAST(salary_min AS STRING), '~'),
            COALESCE(CAST(salary_max AS STRING), '~'),
            COALESCE(pay_period, '~'), COALESCE(salary_currency, '~'),
            COALESCE(CAST(has_health_insurance AS STRING), '~'),
            COALESCE(CAST(has_dental_insurance AS STRING), '~'),
            COALESCE(CAST(has_paid_time_off AS STRING), '~'),
            COALESCE(CAST(has_no_degree_mentioned AS STRING), '~')
        )) AS _sig
    FROM deduped
),

versions AS (
    -- Keep a row only if the code is different from the time before
    SELECT *
    FROM (
        SELECT *,
            LAG(_sig) OVER (PARTITION BY job_id ORDER BY searched_at) AS _prev_sig
        FROM sigged
    )
    WHERE _prev_sig IS NULL OR _sig != _prev_sig
)

SELECT
    * EXCEPT (_sig, _prev_sig),
    MD5(CONCAT(job_id, '|', CAST(searched_at AS STRING))) AS dbt_scd_id,
    searched_at AS dbt_updated_at,
    searched_at AS dbt_valid_from,
    LEAD(searched_at) OVER (PARTITION BY job_id ORDER BY searched_at) AS dbt_valid_to
FROM versions
