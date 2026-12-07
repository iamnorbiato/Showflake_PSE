# Iceberg layer

## Purpose

This layer keeps explicit vehicle-state history in an Apache Iceberg table
managed by Snowflake. The model is SQL-first and uses the Gold fact and
dimensions as its current source of truth.

## Account capability check

On 2026-12-04, the account successfully created a small Snowflake-managed
Iceberg table, inserted one test row, queried it, and dropped it. This confirms
basic create, write, read, and cleanup capability in the current account. The
history `MERGE` and external-engine access are not yet demonstrated.

The layer uses Snowflake as the Iceberg catalog and Snowflake-managed storage
(`EXTERNAL_VOLUME = 'SNOWFLAKE_MANAGED'`). No customer cloud bucket or external
volume is required for this scope.

## History model

`EV_CARS.GOLD.ICEBERG_EV_POPULATION` stores one row per observed state version
of a `DOL_VEHICLE_ID`. `STATE_HASH` fingerprints selected business attributes.
On each manual synchronization:

- A previously unseen vehicle receives its first current version.
- A changed state closes the prior version (`VALID_TO`, `IS_CURRENT = FALSE`)
  and inserts a new current version.
- An unchanged state creates no extra version, so rerunning the same input is
  idempotent.
- The table retains source file, content key, ingestion time, source row index,
  and source identifiers for lineage.

`VALID_FROM` and `VALID_TO` represent **observation time**, based on
`INGESTED_AT`, with inclusive start and exclusive end (`[VALID_FROM, VALID_TO)`).
They do not claim when the change became effective in the vehicle owner's
real-world history. `SOURCE_UPDATED_AT_EPOCH` is retained as source metadata,
but is not treated as a trusted business-effective timestamp. Each version's
lineage points to the source occurrence that first established that observed
state.

If a vehicle disappears from a later Gold snapshot, this V-0 process does not
infer a deletion or close its current version. The source is a population
snapshot and absence alone is not evidence of a deletion event.

## Execution order

Refresh Gold first, then run:

| Order | File | Purpose |
|---|---|---|
| 1 | `07-00-create-iceberg-ev-population.sql` | Create the empty managed Iceberg history table if absent. |
| 2 | `07-01-merge-gold-population-into-iceberg.sql` | Close changed current versions and insert new/current versions in one `MERGE`. |
| 3 | `07-02-review-iceberg-results.sql` | Reconcile current counts, test current-version and interval rules, and inspect one vehicle's timeline. |

This synchronization is manual and is not yet part of the orchestration
procedure or its run-event history. Re-run `07-01` after refreshing Gold to
capture a newly observed state.

If an earlier V-0 `ICEBERG_EV_POPULATION` table was already created without the
history columns, `CREATE TABLE IF NOT EXISTS` will leave that schema unchanged.
Inspect the existing table and plan a reviewed migration before running this
version; do not drop it blindly.

## Interoperability boundary

The table uses the Iceberg format and Snowflake catalog. No external engine
has yet been configured or used to read it. External access through a catalog
or query engine is a separate validation step and must not be described as
demonstrated until tested.

## Representative Build Prompt

The following prompt summarizes the scope and constraints used to guide the
Iceberg V-1 implementation. It is representative; it is not a claim that this
text was submitted verbatim to Cortex Code.

> Extend the Snowflake-managed Iceberg projection into explicit per-vehicle
> state history. Use `DOL_VEHICLE_ID` as the vehicle key and retain selected
> Gold attributes and source lineage. Compare a deterministic hash of business
> attributes; when they change, close the current version and insert the new
> version, while repeated unchanged input creates no duplicate history. Use
> `INGESTED_AT` as observation time and clearly state that it is not a
> business-effective date. Do not infer deletion from absence in a snapshot.
> Provide ordered SQL and review checks for history intervals, current rows,
> counts, lineage, and an individual vehicle timeline. Keep external-engine
> access marked as unverified until actually tested.
