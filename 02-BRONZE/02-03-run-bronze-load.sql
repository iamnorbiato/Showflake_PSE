/* ============================================================================
   File: 02-03-run-bronze-load.sql

   Purpose:
   Trigger one logged Bronze ingestion run.

   Scope:
   The procedure discovers JSON files in the stage, skips filename/content-key
   pairs that already passed MATCH, and processes at most one file per CALL.
   Re-run this statement to process the next eligible file.

   Created at: 2026-12-03
   Created by: Marco Norbiato

   Execution order: 02-03 (after 02-02-create-bronze-load-procedure.sql)
   ============================================================================ */

CALL EV_CARS.RAW.SP_LOAD_EV_POPULATION_BRONZE();
