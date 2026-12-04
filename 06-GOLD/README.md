# Gold layer

## Purpose

Gold presents the current valid EV population as a business-ready fact and descriptive dimensions, with SQL aggregates for the questions supported by this snapshot. It consumes the deduplicated Silver current table; it does not re-parse Bronze or redefine Silver validation.

## Prerequisite

`EV_CARS.GOLD` is created in `01-FOUNDATION/01-00-Foundation.sql`. This layer starts with the Gold dimensions and fact; it does not repeat schema creation.

## Model grain and objects

- `DT_FACT_EV_POPULATION`: one row per current valid `DOL_VEHICLE_ID`.
- `DT_DIM_GEOGRAPHY`: one row per distinct observed administrative and geographic descriptor combination.
- `DT_DIM_VEHICLE_PROFILE`: one row per distinct make, model, model year, EV type, CAFV classification, electric range, and reported base MSRP combination.
- Fact-to-dimension keys are deterministic SHA-256 hashes of ordered descriptor arrays that preserve nulls. The fact derives the same keys directly from Silver. It is not inner-joined to dimensions during materialization, so missing dimension records remain visible to integrity checks rather than dropping fact rows.

The fact retains source file, content key, source modification time, ingestion timestamp, source row position, and Socrata identifiers as lineage.

## Business-ready views

| View | Purpose |
|---|---|
| `V_EV_POPULATION_BY_GEOGRAPHY` | Vehicle counts and share of the observed dataset by state, county, and city. |
| `V_EV_TYPE_MIX_BY_GEOGRAPHY` | BEV/PHEV mix and within-geography share. |
| `V_EV_MAKE_MODEL_YEAR` | Counts by make, model, model year, and EV type, with range and positive-MSRP coverage metrics. |
| `V_CAFV_CLASSIFICATION_BY_GEOGRAPHY` | Counts and within-state share by CAFV classification. |

Shares are percentages of this dataset or group. They are not adoption or market-share rates because the source does not provide a denominator for all registered vehicles. The dataset is primarily Washington State and should not be interpreted as nationally representative.

The source has no reliable vehicle registration or observation date for trend analysis. Model year describes a vehicle, not when it entered the fleet; Socrata update metadata is retained for lineage and is not treated as a historical business event. Gold therefore does not claim year-over-year fleet growth.

`BASE_MSRP` is retained as a source attribute, but zero values are common in this snapshot. The aggregate reports the count and average for positive values separately; it does not treat zero as a valid price or claim an average market price.

## Refresh and pipeline behavior

Gold Dynamic Tables use `WH_HIRE_ME_SNOW`, `REFRESH_MODE = FULL`, and `SCHEDULER = DISABLE`. `06-05-run-manual-gold-refresh.sql` refreshes them explicitly for validation. The Gold-aware orchestration procedure refreshes Silver first, then Gold, then runs Data Quality. A `NO_NEW_FILE` outcome skips both refreshes and the quality run.

## Why SQL Dynamic Tables; why not dbt in this version

The transformation is a compact SQL model over one typed Silver current table, and the exercise already uses manually refreshed Snowflake Dynamic Tables as its transformation layer. For this single-source, 22,183-row V-0 snapshot, introducing a second transformation framework would add project configuration, a separate execution workflow, and duplicated dependency management without a proportional benefit. This is a scope and proportionality trade-off, not a limitation of dbt. dbt becomes worth reconsidering if the number of sources, models, environments, contributors, or deployment requirements grows.

## SQL execution order

| Order | File | Purpose |
|---|---|---|
| 1 | `06-01-create-geography-dimension.sql` | Define geography dimension. |
| 2 | `06-02-create-vehicle-profile-dimension.sql` | Define vehicle profile dimension. |
| 3 | `06-03-create-ev-population-fact.sql` | Define fact at one current vehicle per row. |
| 4 | `06-04-create-gold-aggregate-views.sql` | Create business aggregates. |
| 5 | `06-05-run-manual-gold-refresh.sql` | Manually refresh all Gold Dynamic Tables. |
| 6 | `06-06-review-gold-results.sql` | Check counts, dimension references, and aggregates. |
| 7 | `06-07-add-gold-status-column.sql` | Add Gold status to orchestration history. |
| 8 | `06-08-enable-gold-data-quality-checks.sql` | Replace the quality procedure after Gold exists. |
| 9 | `06-09-enable-gold-pipeline-executor.sql` | Replace the executor to refresh Gold before quality checks. |
| 10 | `06-10-review-pipeline-gold-status.sql` | Review the extended pipeline timeline. |

The sequence is deliberately linear: create Gold objects, refresh and review them, then add the orchestration status column, replace the Data Quality procedure, and replace the executor. The earlier 04 and 05 files remain focused on the layers as they existed before Gold; Gold-dependent changes are versioned here after their prerequisites.

## Rollback and deployment recovery

If the Gold-aware Data Quality or orchestration procedure was already deployed before Gold existed, restore the prior procedure definitions by running the baseline `04-DATA_QUALITY/04-01-create-quality-procedure.sql` and `05-ORCHESTRATION/05-01-create-pipeline-executor.sql` from the pre-Gold commit. These scripts replace only the procedures; they do not drop tables or erase pipeline history. The revised 04/05 source files in the repository are restored to that baseline.

If `GOLD_STATUS` was already added to `ORCHESTRATION_RUN_LOG`, leave it in place. It is an additive, unused column while the baseline executor is active. The migration in `06-07` uses `ADD COLUMN IF NOT EXISTS`, so the ordered Gold rollout safely reuses it. A failed call may have persisted checks completed before the missing Gold reference raised an error; Snowflake procedures are not atomic by default. Inspect recent run IDs and keep those rows as execution evidence; do not delete them. The next complete quality run will become the latest result.

```sql
SELECT PIPELINE_RUN_ID,
       MIN(CHECKED_AT) AS FIRST_CHECKED_AT,
       MAX(CHECKED_AT) AS LAST_CHECKED_AT,
       COUNT(*) AS PERSISTED_CHECKS
FROM EV_CARS.ANALYTICS.DATA_QUALITY_CHECK_RESULTS
GROUP BY PIPELINE_RUN_ID
ORDER BY LAST_CHECKED_AT DESC
LIMIT 5;
```

## Ordered Gold rollout

1. Confirm `EV_CARS.GOLD` is present from the Foundation script.
2. Run `06-01` through `06-04` to define dimensions, fact, and aggregate views.
3. Run `06-05` to refresh Gold, then `06-06` to verify counts and references.
4. Run `06-07` to add the orchestration status column if needed.
5. Run `06-08` to deploy Gold-aware Data Quality.
6. Run `06-09` to deploy the Gold-aware executor.
7. Run `06-10` after an end-to-end execution to review status and events.

## Representative Build Prompt

The following prompt reconstructs the scope and constraints used to guide the Gold V-0 implementation. It is a representative prompt for demonstrating the design; it is not a claim that this text was submitted verbatim to Cortex Code.

```text
Build a SQL-first Gold layer for the EV_CARS exercise from the existing Silver current Dynamic Table. Keep the model proportional to the source and the exercise: one current valid vehicle per DOL_VEHICLE_ID in the fact, a geography dimension, a vehicle profile dimension, and business-ready aggregate views for geography, BEV/PHEV mix, make/model year, and CAFV classification.

Retain source lineage in the fact. Derive deterministic dimension keys consistently in the dimensions and fact, preserving null descriptor values. Do not inner join dimensions while building the fact, so missing references can be measured by Data Quality. Do not claim market adoption or market share without a total-fleet denominator, and do not infer a time trend from model year or source update metadata. Treat zero BASE_MSRP as unpriced; expose positive-price coverage separately.

Use Snowflake SQL and Dynamic Tables with the existing WH_HIRE_ME_SNOW warehouse, FULL refresh, and disabled schedulers. Use the Gold schema already created in the Foundation layer. Provide separate ordered SQL files for the dimensions, fact, aggregate views, manual refresh, reviews, and the Gold-dependent Data Quality and orchestration extensions. Update Data Quality to test fact-to-dimension integrity and Silver-to-Gold row counts. Update the existing orchestration procedure to refresh Gold after Silver and before Data Quality, log the Gold step, and skip it when Bronze has no new matched file. Preserve existing run IDs and history, adding the Gold run status column through an additive migration.

Document the rationale for using the existing SQL/Dynamic Table approach instead of adding dbt to this small single-source V-0, including the conditions that would justify revisiting dbt. Do not add Snowpark, unsupported trial features, or unrequested dashboard implementation in this layer.
```
