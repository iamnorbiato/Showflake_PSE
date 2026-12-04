# Orchestration

## Purpose

This layer coordinates the implemented Bronze, Silver, and Data Quality steps
with SQL. It reuses their existing procedures and Dynamic Tables; it does not
recreate source data, transformations, or quality rules.

## Run identity

The orchestration procedure generates a `PIPELINE_RUN_ID`. Bronze retains its
own `RUN_ID`; the orchestration run log and Bronze event details preserve the
mapping between the two. Data Quality receives the orchestration
`PIPELINE_RUN_ID`, so its check rows join directly to the end-to-end run.

## Execution behavior

1. Call the existing Bronze procedure once. It selects at most one eligible
   JSON file and records its own run and event logs.
2. Continue only when Bronze returns `SUCCEEDED` and reconciliation `MATCH`.
3. If Bronze returns `NO_NEW_FILE`, record the run and mark Silver and Data
   Quality as skipped. No refresh is run for unchanged input.
4. On a successful Bronze match, refresh the three manual Silver Dynamic Tables
   together: parsed, current, and invalid/quarantine.
5. Run Data Quality after the Silver refresh with the orchestration run ID.
   `WARN` is recorded as `SUCCEEDED_WITH_WARNINGS`; `FAIL` marks the pipeline as
   `FAILED_DATA_QUALITY`.
6. Record step events, final status, child Bronze ID, result details, and errors.

The current pipeline ends at Data Quality. Gold steps and Gold referential
checks will be added when the Gold layer is built.

## Manual task and schedule

One root Task calls the orchestration procedure. Its daily schedule definition
is a placeholder, and the task is explicitly suspended. It does not run
automatically. Use `EXECUTE TASK ... AWAIT` for a manual run. Do not resume the
task until an automatic cadence is agreed.

The procedure refreshes Silver only after Bronze succeeds with `MATCH`. Since
Data Quality reads Silver, it runs after that refresh. Dynamic Table schedulers
remain disabled; the executor performs the refresh directly.

## SQL execution order

| Order | File | Purpose |
|---|---|---|
| 1 | `05-00-create-orchestration-control-tables.sql` | Create top-level run and event logs. |
| 2 | `05-01-create-pipeline-executor.sql` | Create the end-to-end SQL executor. |
| 3 | `05-02-create-manual-pipeline-task.sql` | Define the root Task and leave it suspended. |
| 4 | `05-03-run-pipeline-manually.sql` | Execute one run on demand and wait for completion. |
| 5 | `05-04-review-pipeline-runs.sql` | Review summaries, step timeline, and correlated quality checks. |

## Current boundaries

- Bronze remains one file per procedure call.
- A failed Bronze load or non-matching reconciliation stops downstream work.
- A no-new-file run does not refresh Silver or append another Data Quality run.
- The Task has a schedule definition but remains suspended pending a business
  cadence and an explicit decision to enable automation.
- The executor covers Bronze, Silver, and Data Quality only; Gold is a later
  extension.

## Representative Build Prompt

The following prompt reconstructs the scope and constraints used to guide the Orchestration V-1 implementation. It is a representative prompt for demonstrating the design; it is not a claim that this text was submitted verbatim to Cortex Code.

```text
Build a SQL-first orchestration layer for the EV_CARS Snowflake pipeline. Reuse the existing Bronze load procedure, Silver Dynamic Tables, and Data Quality procedure. Do not recreate or reload those layers.

Create top-level run and ordered event logs. The orchestration procedure should generate a PIPELINE_RUN_ID, call the Bronze procedure once, capture and log Bronze's independent RUN_ID, and pass the parent PIPELINE_RUN_ID to Data Quality so the execution can be traced end to end without changing Bronze's run-ID contract.

Continue only when Bronze returns SUCCEEDED with reconciliation MATCH. If Bronze returns NO_NEW_FILE, record the outcome and mark Silver refresh and Data Quality as skipped; do not spend compute refreshing unchanged data. If Bronze fails or reconciliation does not match, stop downstream steps and record the failure.

After a successful Bronze MATCH, manually refresh the parsed, current, and quarantine Silver Dynamic Tables together, then run Data Quality with the parent pipeline ID. Treat WARN as SUCCEEDED_WITH_WARNINGS and FAIL as a failed pipeline outcome. Record each step's start and completion, final status, child Bronze ID, returned summaries, and errors.

Create one Snowflake Task to call the orchestration procedure. Give it a placeholder daily schedule but leave it suspended; provide a separate SQL file to trigger a single manual run and wait for completion. Do not enable the automatic schedule until a business cadence is agreed. Keep task creation, manual execution, and run/event review in separate SQL files.

For this version, stop after Data Quality. Document how Gold refresh and Gold quality checks will be added when the Gold layer exists. Do not add one Task per processing step or duplicate transformation logic in the executor.
```
