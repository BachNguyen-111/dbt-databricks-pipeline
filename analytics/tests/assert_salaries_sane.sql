{{ config(severity='warn') }}

SELECT
    job_id,
    search_term,
    job_title,
    salary_min,
    salary_max,
    pay_period,
    salary_currency
FROM {{ ref('stg_job_postings') }}
WHERE pay_period = 'a year'
  AND COALESCE(salary_max, salary_min) >= 1000000
  AND salary_currency = 'USD'