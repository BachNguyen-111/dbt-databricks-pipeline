{% set extension_keywords = [
     "No degree mentioned", 
     "Health insurance", 
     "Dental insurance", 
     "Paid time off"]
%}

WITH source AS ( 
    SELECT *
    FROM {{ source ('jobs', 'raw_job_postings') }}
    WHERE error IS NOT TRUE
       AND job_id IS NOT NULL
),

parsed AS (
SELECT 
    *,
    from_json(job_extensions_raw, 'array<string>') AS job_extensions
FROM source
),

cleaned AS ( 
SELECT
    job_id,
    job_title,
    TRIM(company_name) AS company_name,
    job_location,
    REGEXP_REPLACE(job_via, '^via', '') AS source_platform,
    job_posted_at,
    job_salary,
    {{ parse_salary('min')}} AS salary_min,
    {{ parse_salary('max') }} AS salary_max,
    -- The end of the text says how often: 'a year', 'an hour'
    NULLIF(REGEXP_EXTRACT(job_salary, '(an? (year|hour|month|week|day))$', 1), '') AS pay_period,
    -- The text before the number says which money. Nothing there means US dollars
    CASE
        WHEN TRIM(REGEXP_EXTRACT(job_salary, '^([^0-9]*)', 1)) = '' THEN 'USD'
        ELSE TRIM(REGEXP_EXTRACT(job_salary, '^([^0-9]*)', 1))
    END AS salary_currency,
    ({{ parse_salary('min') }} + {{ parse_salary('max') }})/2 AS salary_avg,
    job_schedule_type,
    job_work_from_home,
    search_date,
    search_term,
    search_location,
    search_time AS searched_at,
    {% for keyword in extension_keywords -%}
    array_contains( job_extensions, '{{keyword}}')
        AS has_{{ slugify(keyword) }}
    {{- "," if not loop.last}}
    {% endfor %}
FROM parsed
)
SELECT * FROM cleaned