# Databricks notebook source
# MAGIC %md
# MAGIC # Load the raw job ads
# MAGIC Downloads the files from GitHub into Databricks and saves them as two tables. Nothing in them is changed.
# MAGIC
# MAGIC To run it, import this file into Databricks as a notebook and press **Run all**.
# MAGIC You can run it again at any time. Files that are already there are skipped.

# COMMAND ----------

REPO = "lukebarousse/dbt_Analytics_Engineering_Course"
TAG = "dataset-v1"
VOLUME = "/Volumes/raw/jobs/files"

MONTHS = [
    "2025-07", "2025-08", "2025-09", "2025-10", "2025-11", "2025-12",
    "2026-01", "2026-02", "2026-03", "2026-04", "2026-05", "2026-06",
]
FILES = [f"raw_job_postings_{m}.parquet" for m in MONTHS] + ["raw_job_skills.parquet"]

# COMMAND ----------

# Make a place for the raw data. Only this notebook writes here
spark.sql("CREATE CATALOG IF NOT EXISTS raw")
spark.sql("CREATE SCHEMA IF NOT EXISTS raw.jobs")
spark.sql("CREATE VOLUME IF NOT EXISTS raw.jobs.files")

# COMMAND ----------

# Download the files (about 85 MB)
import urllib.request, os

for name in FILES:
    dest = f"{VOLUME}/{name}"
    if os.path.exists(dest):
        print(f"  already have {name}")
        continue
    print(f"  downloading {name} ...")
    urllib.request.urlretrieve(f"https://github.com/{REPO}/releases/download/{TAG}/{name}", dest)

print("Done.")

# COMMAND ----------

# Save them as tables, exactly as they are
spark.sql(f"""
    CREATE OR REPLACE TABLE raw.jobs.raw_job_postings AS
    SELECT * FROM read_files('{VOLUME}/raw_job_postings_*.parquet', format => 'parquet')
""")
spark.sql(f"""
    CREATE OR REPLACE TABLE raw.jobs.raw_job_skills AS
    SELECT * FROM read_files('{VOLUME}/raw_job_skills.parquet', format => 'parquet')
""")

# COMMAND ----------

# Expected: 843,097 ads and 3,304,574 skill rows
display(spark.sql("""
    SELECT 'raw_job_postings' AS table, COUNT(*) AS rows FROM raw.jobs.raw_job_postings
    UNION ALL
    SELECT 'raw_job_skills', COUNT(*) FROM raw.jobs.raw_job_skills
"""))
