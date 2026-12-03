/* ============================================================================
   File: 02-05-remove-source-from-stage.sql

   Purpose:
   Optionally remove one already accepted source file from the internal stage.

   Scope:
   This is the final, optional Bronze action. First run the SELECT below and
   verify the exact SOURCE_FILE from a SUCCEEDED / MATCH run. Then copy its
   relative path into the REMOVE statement. This removes only that one file.

   Created at: 2026-12-03
   Created by: Marco Norbiato

   Execution order: 02-05 (optional; only after 02-04)
   ============================================================================ */

-- Set the run ID only after its MATCH result has been reviewed.
SET V_RUN_ID_TO_CLEANUP = 'paste-accepted-run-id-here';

SELECT SOURCE_FILE, RUN_STATUS, RECONCILIATION_STATUS
FROM EV_CARS.RAW.BRONZE_PIPELINE_RUN_LOG
WHERE RUN_ID = $V_RUN_ID_TO_CLEANUP
  AND RUN_STATUS = 'SUCCEEDED'
  AND RECONCILIATION_STATUS = 'MATCH';

-- After confirming the one filename above, replace the placeholder below
-- with its exact relative path. Keep this statement commented until verified.
-- REMOVE @EV_CARS.RAW.STG_EV_CARS_RAW/<SOURCE_FILE_FROM_ACCEPTED_RUN>;
