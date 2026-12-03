# Bronze layer

## Assumptions
- JSON source files are uploaded to `EV_CARS.RAW.STG_EV_CARS_RAW`.
- The procedure processes only JSON documents with the EV Population structure:
  a root object containing `data` and `meta.view.columns` arrays.
- Each `CALL` processes at most one filename/content-key pair without a prior
  successful `MATCH` run. This also creates an auditable run for a bootstrap
  file already present in Bronze. Identical content under a different filename
  is logged as a file run but is not duplicated in the raw payload table.
- The next eligible file is selected by `METADATA$FILENAME ASC`, then
  `METADATA$FILE_LAST_MODIFIED ASC`.
- If processing fails or reconciles as `NOT MATCH`, it remains eligible for
  retry even if its payload was appended before the failure. It is selected
  again first on the next call; later files wait until it passes `MATCH` or is
  removed from Stage.
- A call with no new file is logged as `NO_NEW_FILE` and does not fail.

## SQL execution order

| Order | File | Statements | Purpose |
|---|---|---:|---|
| 1 | `02-00-create-raw-table.sql` | 1 | Create the RAW payload table. |
| 2 | `02-01-create-bronze-control.sql` | 7 | Add file metadata and create/update run and event logs. |
| 3 | `02-02-create-bronze-load-procedure.sql` | 1 procedure | Create the automatic one-file discovery/load procedure. |
| 4 | `02-03-run-bronze-load.sql` | 1 | Process one next eligible file; rerun to process another. |
| 5 | `02-04-review-bronze-run-history.sql` | 3 | Review run history and one run's event timeline. |
| 6 | `02-05-remove-source-from-stage.sql` | 2 + optional `REMOVE` | Identify one accepted file and optionally remove only that file. |

Run the setup files in numeric order. After each `CALL`, review the run and its
events. Repeat the `CALL` and review steps to drain the Stage one file at a time.
Run the final cleanup only after reviewing a `SUCCEEDED` / `MATCH` result.



> **Bronze scope:** This ingestion flow accepts EV Population documents that conform to the expected structure, including `data` and `meta.view.columns`. Valid JSON files in other formats, or files without enough metadata to interpret their records, are outside this workload’s scope and are not loaded by this pipeline. The absence of this header alone does not mean the data is invalid or lacks value; it means this pipeline cannot confirm compatibility with its current contract. This incompatible file might block the processing files queue but it is intentionalentao .

