WITH job_postings AS (
    SELECT * FROM {{ ref('fct_job_postings') }}
)

SELECT
    company_name,
    COUNT(*) AS total_job_postings,
    -- Only US dollars per year. Mixing in hourly pay or other money would be wrong.
    -- The filter sits here so that jobs without a salary still count above.
    AVG(CASE
        WHEN salary_currency = 'USD' AND pay_period = 'a year'
        THEN salary_avg
    END) AS avg_salary_year
FROM job_postings
-- Ads without a company name do not belong to any company, so they stay out
WHERE company_name IS NOT NULL
GROUP BY company_name
