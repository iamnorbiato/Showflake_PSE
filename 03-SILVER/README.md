# Silver Layer

## Purpose

The Silver layer transforms the raw EV Population document into structured, typed, and validated vehicle records. It preserves source lineage, isolates invalid records for review, and reconciles the records processed from Bronze.

The implementation is SQL-first and limited to the transformations needed for this dataset and exercise.

## Source Profile

The profiled source file contains 22,183 records. Each record has 28 positional values: eight Socrata metadata fields followed by 20 vehicle attributes. Field names and order are described in `meta.view.columns`.

The Socrata `:position` value is `0` in every record, so it is not a usable row position. Silver retains the actual zero-based index in the source `data` array as `SOURCE_ROW_INDEX`.

## Key and Deduplication

### Vehicle key

`DOL Vehicle ID` is the Silver deduplication key for the profiled file. It is populated and unique across all 22,183 records in that file. Its stability across future overlapping files remains to be verified when such files are available.

`VIN (1-10)` is retained as a vehicle attribute, not used as a unique key. It has 4,986 distinct values in this file, and a single value occurs in as many as 91 records.

### Winner selection

The Socrata `:updated_at` field is represented as epoch seconds, but only six distinct values occur across the file; 18,977 records share the most common value. It is not used as the winner-selection timestamp.

For valid duplicate keys across source occurrences, Silver selects the most recently ingested occurrence. Timestamp ties are resolved by this deterministic order:

1. `SOURCE_FILE` ascending.
2. `SOURCE_CONTENT_KEY` ascending.
3. `SOURCE_ROW_INDEX` descending.

This rule selects the latest arrival to Bronze, with stable provenance-based tie-breaks. It does not claim that the selected occurrence is the latest business version.

## Provenance

Each parsed source occurrence retains:

- Source filename.
- Source content key.
- Stage file modification timestamp.
- Bronze ingestion timestamp.
- Zero-based source row index.
- Socrata source identifiers and the original source row payload.

These fields make the current record, duplicate decisions, and quarantined records traceable to their Bronze source occurrence.

## Parsing, Types, and Normalization

Silver validates the exact ordered list of 28 field names in `meta.view.columns` before interpreting positional values. Values are mapped using the positions from that verified source contract. A missing, reordered, or incompatible field list is classified as a schema mismatch and routed to quarantine rather than silently interpreted.

The initial rules are:

- Trim surrounding whitespace from text values and normalize blank text to `NULL`.
- Store `DOL Vehicle ID`, `VIN (1-10)`, postal codes, Census Tract, and computed-region identifiers as text so they remain identifiers.
- Convert `Model Year`, `Electric Range`, `Base MSRP`, and `Legislative District` to integer numeric types.
- Normalize state abbreviations to uppercase.
- Preserve optional source nulls; a null in an optional descriptive or geographic attribute does not by itself make a record invalid.
- Preserve `Base MSRP = 0` as observed. Zero occurs in 21,520 records and is not treated as missing or invalid.
- Convert the source point value from WKT into Snowflake `GEOGRAPHY`. A populated value that cannot be parsed is quarantined; a source null remains null.

## Quarantine

A source occurrence is quarantined with explicit reason code(s) when:

- The source schema does not match the expected ordered field contract.
- The required `DOL Vehicle ID` is missing or blank.
- A populated numeric field cannot be converted to an integer or is negative.
- A populated geocoded point cannot be parsed as `GEOGRAPHY`.

Optional nulls and valid duplicate records that lose winner selection are not data-quality failures. Valid duplicate losers are accounted for separately from quarantined records.

## Reconciliation

The reconciliation accounts for every source record occurrence processed from Bronze as one of:

1. A selected valid Silver record.
2. A valid duplicate occurrence superseded by the selected record for the same key.
3. A quarantined invalid or schema-incompatible record.

The reconciliation reports these categories separately so duplicate handling is not confused with data rejection.

## Snowflake Refresh Design

Silver Dynamic Tables use `WH_HIRE_ME_SNOW` with automatic scheduling disabled. They are initialized and refreshed manually after the Bronze load, which avoids leaving refresh work scheduled while this layer has only one source file. The DDL keeps `TARGET_LAG = '5 minutes'` commented as a future automatic-refresh setting; it is not active alongside `SCHEDULER = DISABLE`.

Run `03-05-run-manual-silver-refresh.sql` after creating or updating the Bronze source data. Its single `ALTER DYNAMIC TABLE ... REFRESH` statement names the parsed, current, and quarantine tables together so the dependent pipeline refreshes at a consistent data timestamp. Run it again after each later Bronze load. The three Dynamic Tables use `INITIALIZE = ON_SCHEDULE`, so their initial population also waits for this manual refresh.

The parsed table includes a `GEOGRAPHY` column. Snowflake supports geospatial data types in Dynamic Tables with `FULL` refresh, so the Silver Dynamic Tables explicitly use `REFRESH_MODE = FULL`. This keeps refresh behavior deterministic for the current 22,183-row source.

## SQL Execution Order

| Order | File | Object or action |
|---|---|---|
| 1 | `01-FOUNDATION/01-04-create-quarantine-schema.sql` | Create `EV_CARS.QUARANTINE`. |
| 2 | `03-SILVER/03-00-create-parsed-dynamic-table.sql` | Create parsed and classified source occurrences. |
| 3 | `03-SILVER/03-01-create-current-dynamic-table.sql` | Create one valid current row per `DOL_VEHICLE_ID`. |
| 4 | `03-SILVER/03-02-create-quarantine-dynamic-table.sql` | Create the invalid-record quarantine output. |
| 5 | `03-SILVER/03-03-create-duplicate-audit-view.sql` | Create the duplicate winner/loser audit view. |
| 6 | `03-SILVER/03-04-create-reconciliation-view.sql` | Create the Bronze-to-Silver reconciliation view. |
| 7 | `03-SILVER/03-05-run-manual-silver-refresh.sql` | Manually refresh the three Dynamic Tables after Bronze data is available. |
| 8 | `03-SILVER/03-06-review-silver-results.sql` | Run read-only data-quality, duplicate, refresh-history, and reconciliation checks. |

All object definitions use fully qualified names. The review script contains SELECT and SHOW statements only.

## Decisions to Revisit with New Evidence

- Verify that `DOL Vehicle ID` remains stable when future overlapping source files arrive.
- Reassess winner selection if the source begins providing a reliable per-record update timestamp.
- Revisit refresh mode or target lag if source volume, freshness needs, or account capabilities change.

## Design Notes

The implementation will favor clear transformation rules, traceable records, and explicit reconciliation. Decisions will be documented as profiling results clarify the source data and the requirements.

## V-0 Validation Outcome

The first manual Silver run was validated against the staged Bronze source:

- Parsed source occurrences: 22,183.
- Valid parsed records: 22,183.
- Distinct, populated `DOL_VEHICLE_ID` values: 22,183.
- Current Silver records after manual refresh: 22,183.
- Quarantined records: 0.
- Duplicate-key occurrences: 0.
- Bronze-to-Silver reconciliation: `MATCH`.

The Dynamic Tables are configured with `SCHEDULER = DISABLE`; therefore, run `03-05-run-manual-silver-refresh.sql` after a Bronze load and before reviewing or querying refreshed Silver results. The initial check showed why this ordering matters: the parsed table could contain source rows before its dependent Dynamic Tables had been populated. The SQL sequence is currently run and validated step by step. Consolidating or automating the load and refresh sequence is deferred until the V-0 components have been validated.

## Representative Build Prompt

The following prompt reconstructs the scope and constraints used to guide the Silver V-0 implementation. It is a representative prompt for demonstrating the design; it is not a claim that this text was submitted verbatim to Cortex Code.

```text
Build the Silver layer for the EV_CARS Snowflake exercise using SQL as the primary implementation language. Use the existing Bronze table EV_CARS.RAW.RAW_EV_POPULATION_DOCUMENT and the profiled ElectricVehiclePopulationData.json structure: a Socrata document with 28 ordered fields per source row, consisting of eight metadata fields and 20 vehicle attributes.

Before implementing, use the source profile and the existing Bronze contract. Parse the vehicle attributes into typed columns, preserve each source occurrence and its lineage (source file, content key, file modification time, Bronze ingestion time, source array index, source metadata, and original row payload), and validate the expected ordered field list before mapping positional values.

Measure and enforce data quality with explicit reason codes. Preserve optional nulls, retain Base MSRP zero as a source value, and route incompatible schemas, missing DOL Vehicle ID keys, invalid populated numeric values, and unparsable populated geospatial points to EV_CARS.QUARANTINE. Use DOL_VEHICLE_ID as the candidate key based on the source profile; do not treat VIN (1-10) as unique. Deduplicate valid source occurrences deterministically by ingestion timestamp and provenance, and document that this selects arrival precedence rather than the latest business version.

Create SQL Dynamic Tables for parsed records, one current valid row per DOL_VEHICLE_ID, and invalid records in quarantine. Create SQL views for duplicate winner/loser evidence and Bronze-to-Silver reconciliation. Reconciliation must separately account for selected valid records, valid duplicate losers, and invalid quarantined records; do not let a superficial arithmetic MATCH hide missing winners or unaccounted records.

For V-0, disable automatic Dynamic Table scheduling, leave a five-minute TARGET_LAG only as a commented future option, and provide a separate manual refresh SQL step to run after the DDL and after each Bronze load. Use FULL refresh where required by the GEOGRAPHY column. Provide read-only review queries for refresh state, valid/current counts, quarantine reasons, duplicate evidence, and reconciliation. Keep object creation, refresh, and review in correctly ordered separate SQL files. Document assumptions and decisions in the Silver README. Do not implement SCD Type 2 or automate the pipeline yet.
```
