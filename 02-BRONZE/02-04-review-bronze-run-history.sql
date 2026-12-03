/* ============================================================================
   File: 02-04-review-bronze-run-history.sql

   Purpose:
   Review file selection, run-level reconciliation, and ordered pipeline events.

   Scope:
   The first query shows all recent runs, including NO_NEW_FILE runs. Set
   V_RUN_ID_TO_REVIEW in the second section to inspect one run's event timeline.

   Created at: 2026-12-03
   Created by: Marco Norbiato

   Execution order: 02-04 (after a procedure call)
   ============================================================================ */

SELECT
  RUN_ID,
  PIPELINE_NAME,
  PROCEDURE_NAME,
  SOURCE_FILE,
  SOURCE_CONTENT_KEY,
  SOURCE_FILE_LAST_MODIFIED,
  RUN_STATUS,
  STARTED_AT,
  FINISHED_AT,
  EXPECTED_RECORD_COUNT,
  ACTUAL_RECORD_COUNT,
  EXPECTED_COLUMN_COUNT,
  ACTUAL_COLUMN_COUNT,
  BRONZE_DOCUMENT_COUNT,
  BRONZE_ROWS_INSERTED,
  RECONCILIATION_STATUS,
  ERROR_MESSAGE
FROM EV_CARS.RAW.BRONZE_PIPELINE_RUN_LOG
ORDER BY STARTED_AT DESC;

-- Replace this with the RUN_ID from the run you want to inspect.
SET V_RUN_ID_TO_REVIEW = 'paste-run-id-here';

SELECT
  EVENT_NUMBER,
  EVENT_NAME,
  EVENT_STATUS,
  EVENT_AT,
  DETAILS
FROM EV_CARS.RAW.BRONZE_PIPELINE_EVENT_LOG
WHERE RUN_ID = $V_RUN_ID_TO_REVIEW
ORDER BY EVENT_NUMBER;
