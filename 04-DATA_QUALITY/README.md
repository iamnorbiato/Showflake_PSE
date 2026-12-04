# Data Quality

## Purpose

This layer measures and records data quality across the EV Population pipeline. SQL owns the checks and persisted metrics. Streamlit presents the latest execution, outcomes, exceptions, and history; it does not recalculate business rules.

Data Quality observes Bronze and Silver outputs. It does not repeat Silver parsing, deduplication, normalization, or quarantine transformations.

## V-0 Execution Model

The current implementation is manually executed and ready to be called by the future pipeline executor:

1. Load or update Bronze.
2. Run the Silver Dynamic Table refresh.
3. Call `EV_CARS.ANALYTICS.SP_RUN_DATA_QUALITY()`.
4. Review `EV_CARS.ANALYTICS.V_DATA_QUALITY_DASHBOARD` and the persisted results.

The procedure accepts an optional `PIPELINE_RUN_ID`. A standalone V-0 call generates an ID; the future executor will pass its shared run ID so Bronze, Silver, and Data Quality results can be correlated. It returns that ID with `PASS`, `WARN`, or `FAIL` summary counts so the future executor can decide whether to continue. The procedure records check outcomes. The orchestration layer will own the end-to-end start, completion, failure, and step event timeline.

## Checks

| Category | V-0 behavior | Outcome meaning |
|---|---|---|
| Schema | Counts source occurrences that fail Silver's expected ordered 28-field contract. | `PASS` when all parsed occurrences match; otherwise `FAIL`. No data is `NOT_CONFIGURED`, with a separate data-presence check failing. |
| Completeness | Requires `DOL_VEHICLE_ID`; measures null coverage for each optional current attribute. | Missing key is `FAIL`; optional nulls are visible as `WARN` and do not reject rows. No data is `NOT_CONFIGURED`. |
| Uniqueness | Checks one current row per valid key and reports valid source duplicate losers handled by Silver. | Broken current-key uniqueness is `FAIL`; handled source duplicates are `WARN`. No data is `NOT_CONFIGURED`. |
| Referential integrity | Records the check as not applicable while no Gold fact-to-dimension relationships exist. | Becomes an executable check when those relationships are defined in Gold. |
| Business rule | Measures the exercise example `ELECTRIC_RANGE > 0`. | Zero values are `WARN` for review by vehicle type; this check does not reject or quarantine records. |
| Freshness | Measures minutes since the latest Bronze ingestion. | `NOT_CONFIGURED` until a business freshness threshold is agreed; no SLA is invented. |
| Lineage | Checks source file, content key, ingestion time, and source array index on parsed occurrences. | Missing provenance is `FAIL`. |
| Cross-layer reconciliation | Compares Bronze declared row counts to parsed occurrences and independently derives valid winners, duplicate losers, and invalid rows. | `FAIL` if current/quarantine materialization or record accounting differs. Gold reconciliation is added with the Gold layer. |

The independent reconciliation check does not infer duplicate counts by subtracting the current row count from valid occurrences. It ranks valid parsed keys directly, so a missing or stale current table cannot be misreported as duplicate handling.

## Result Contract for Streamlit

`EV_CARS.ANALYTICS.DATA_QUALITY_CHECK_RESULTS` stores one row per check and run, including category, layer, severity, status, observed/expected values, issue count, check timestamp, and details. `EV_CARS.ANALYTICS.V_DATA_QUALITY_DASHBOARD` exposes every check from the most recent run. The results table retains history for trend views.

Suggested dashboard panels:

- Latest run summary: pass, warning, fail, not-applicable, and not-configured counts.
- Check results grouped by category and layer.
- Completeness by field and freshness age.
- Reconciliation totals and lineage checks.
- Historical quality status and issue-count trends.
- Warning/failure details for investigation.

Streamlit files remain under `10-STREAMLIT`; this layer supplies the SQL result contract they query.

## SQL Execution Order

| Order | File | Purpose |
|---|---|---|
| 1 | `04-00-create-quality-results-table.sql` | Create the append-only per-check result table. |
| 2 | `04-01-create-quality-procedure.sql` | Create the SQL checks and result writer. |
| 3 | `04-02-create-quality-dashboard-view.sql` | Create the latest-run view for SQL and Streamlit. |
| 4 | `04-03-run-quality-checks.sql` | Run the V-0 checks manually after Silver refresh. |
| 5 | `04-04-review-quality-results.sql` | Review current outcomes and history. |

## Known Scope Boundaries

- Referential integrity is explicitly `NOT_APPLICABLE` until Gold relationships exist; it must not be presented as passed.
- Freshness is measured but not passed or failed until an SLA is defined.
- The `ELECTRIC_RANGE > 0` example is surfaced as a warning until its applicability is confirmed by `EV_TYPE` and the profile; no records are modified by this check.
- External notifications and scheduled execution are not implemented here. The future orchestration layer will call the procedure and record pipeline-level events; Streamlit will display the recorded status.
- Bronze-to-Gold and Silver-to-Gold reconciliations are added after Gold is built.

## Representative Build Prompt

The following prompt reconstructs the scope and constraints used to guide the Data Quality V-0 implementation. It is a representative prompt for demonstrating the design; it is not a claim that this text was submitted verbatim to Cortex Code.

```text
Build the Data Quality V-0 layer for the EV_CARS Snowflake exercise using SQL. Use the existing Bronze and Silver objects as inputs. Do not repeat Silver parsing, normalization, deduplication, or quarantine logic, and do not modify source data.

Create an append-only result table with one row per check and pipeline run, including check identity, category, data layer, severity, status, observed and expected values, issue count, timestamp, and details. Create a SQL procedure that accepts an optional PIPELINE_RUN_ID: use the supplied ID when called by the future pipeline executor, and generate an ID for a standalone manual run.

Implement checks for source schema, required-key and optional-field completeness, current-key uniqueness, valid duplicate handling, the example ELECTRIC_RANGE > 0 business rule, freshness, source lineage, and Bronze-to-Silver reconciliation. Use explicit statuses such as PASS, WARN, FAIL, NOT_APPLICABLE, and NOT_CONFIGURED. Do not invent a freshness SLA. Keep optional-field nulls informational, profile zero electric range by EV_TYPE as a warning, and do not reject records through this measurement check. Keep referential integrity NOT_APPLICABLE until Gold fact and dimension relationships exist.

Make the Silver classification reconciliation independently count expected winners, valid duplicate losers, and invalid rows; compare those counts with the materialized current and quarantine outputs so stale or missing outputs cannot be mistaken for handled duplicates. Return a compact PASS/WARN/FAIL summary for the future executor.

Create a latest-run view for SQL and Streamlit while preserving historical results in the table. Keep object creation, procedure creation, manual invocation, and review queries in separate ordered SQL files. Document the result contract, current boundaries, execution order, and future Gold checks in the README. Do not add external alerting or scheduled execution in V-0.
```
