# What do companies want when they hire a data analyst?

I had a year of job ads for data analysts, data engineers and data scientists: 491,140 different jobs from 65,970 companies. I sorted them so that anyone can ask questions like this one.

**For data analysts the answer is SQL, then Excel.** Python comes third.

| | Data analyst | Data engineer | Data scientist |
| --- | --- | --- | --- |
| 1 | SQL 43% | Python 64% | Python 63% |
| 2 | Excel 32% | SQL 63% | SQL 44% |
| 3 | Python 28% | AWS 41% | R 29% |
| 4 | Power BI 27% | Azure 39% | AWS 19% |
| 5 | Tableau 22% | Spark 35% | Azure 16% |

*Share of all jobs of that kind that name the skill. July 2025 to June 2026.*

## How it works

![From the raw files to the finished tables](img/dbt_pipeline.png)

The raw data is a mess. The same ad shows up on many days, and the pay is written as text, like "100K to 186K a year". It goes through these steps in the cloud, on a service called Databricks:

1. **Load** the raw files and change nothing.
2. **Clean** them: drop failed downloads, turn the pay into numbers.
3. **Connect** jobs, companies and skills in four tables.
4. **Remember.** Ads change. If a company raises the pay, both versions are kept.
5. **Check** with 19 tests, for example that no job is in there twice and no salary is below zero.

The tool that runs steps 2 to 5 is called dbt.

## Decisions behind the numbers

- **Only compare pay that can be compared.** The ads use more than 100 signs for money, and pay by the hour, day, week, month or year. The average per company only uses yearly pay in US dollars.
- **No money sign means US dollars.** That is a guess, so it is written next to the column.
- **Strange values raise a warning and stay in.** Some ads really say "800K to 1M a year". I want to see them, but they should not stop everything.
- **Known jobs are updated, not added again.** Each load only looks at new ads and the last day before them.

## Look around

- [Every table and column, explained](https://bachnguyen-111.github.io/dbt-databricks-pipeline/), with a map of how they connect
- [The question about skills](analytics/analyses/in_demand_skills.sql), as SQL
- [The first version](https://github.com/BachNguyen-111/dbt-duckdb-pipeline), smaller, which looks at remote jobs and runs by itself every week

## Keep in mind

- The skills were found in the text of the ads by a program. If it found nothing, the job still counts, so the real shares are probably higher.
- These are ads. One ad can stand for several open positions, or for none.
- I start this version by hand. Making it run every night is the next step.

## Files

```
analytics/   the steps in dbt
  models/      clean, count, connect
  snapshots/   remembers old versions of an ad
  seeds/       a list of 1,422 skills and what kind they are
  tests/       my own checks
  macros/      small helpers, like the one that reads the pay
docs/        the website with all tables and columns
scripts/     loads the raw files, builds the first year of history
```

To run it, you need [uv](https://docs.astral.sh/uv/) and a Databricks account.

1. Import `scripts/load_raw.py` into Databricks as a notebook and run it.
2. Run `uv sync`, and add your Databricks login to `~/.dbt/profiles.yml` under the name `databricks`.
3. Build and check everything:
   ```bash
   cd analytics
   uv run dbt build
   ```
4. Once: run `scripts/backfill_job_postings_snapshot.sql` in Databricks to build the first year of history.
5. Get the SQL for the top skills of one job, and run it in Databricks:
   ```bash
   uv run dbt compile --select in_demand_skills --vars '{job_title: "Data Analyst"}'
   ```

I built this while following project 2 of Luke Barousse's [dbt course](https://github.com/lukebarousse/dbt_Analytics_Engineering_Course). The data comes from there too.
