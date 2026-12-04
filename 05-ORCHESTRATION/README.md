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
