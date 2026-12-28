WITH skill_categories AS (
    SELECT * FROM {{ ref('skill_categories') }}
),

observations AS (
    SELECT * FROM {{ ref('int_skill_observations') }}
)

-- All 1,422 skills, also the ones no job asks for (they get 0)
SELECT
    skill_id,
    display_name,
    category,
    subcategory,
    COALESCE(postings_with_skill, 0) AS postings_with_skill
FROM skill_categories
LEFT JOIN observations USING (skill_id)
