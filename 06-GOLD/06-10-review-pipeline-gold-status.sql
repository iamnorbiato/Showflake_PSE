/* ============================================================================
   File: 06-10-review-pipeline-gold-status.sql

   Purpose:
   Review pipeline outcomes and the Gold-aware ordered step events.

   Scope:
   Show the most recent run summaries, then the event timeline for the latest
   pipeline run. Bronze's separate run ID is retained on the summary and in the
   Bronze event details; Data Quality uses PIPELINE_RUN_ID directly.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-04
   Created by: Marco Norbiato

   Prerequisites:
   - The orchestration control tables exist.

   Execution order: 06-10 (after the Gold-aware executor has run)
   ============================================================================ */

-- Review recent top-level pipeline runs and their child Bronze IDs.
SELECT
  PIPELINE_RUN_ID,
  RUN_STATUS,
  STARTED_AT,
  FINISHED_AT,
  BRONZE_RUN_ID,
  BRONZE_STATUS,
  SILVER_STATUS,
  GOLD_STATUS,
  DATA_QUALITY_STATUS,
  ERROR_MESSAGE,
  RESULT_DETAILS
FROM EV_CARS.ANALYTICS.ORCHESTRATION_RUN_LOG
ORDER BY STARTED_AT DESC
LIMIT 20;

-- Review the complete ordered timeline for the most recent pipeline run.
WITH LATEST_RUN AS (
  SELECT PIPELINE_RUN_ID
  FROM EV_CARS.ANALYTICS.ORCHESTRATION_RUN_LOG
  ORDER BY STARTED_AT DESC
  LIMIT 1
)
SELECT
  E.PIPELINE_RUN_ID,
  E.EVENT_NUMBER,
  E.STEP_NAME,
  E.EVENT_STATUS,
  E.EVENT_AT,
  E.DETAILS
FROM EV_CARS.ANALYTICS.ORCHESTRATION_EVENT_LOG E
JOIN LATEST_RUN L
  ON E.PIPELINE_RUN_ID = L.PIPELINE_RUN_ID
ORDER BY E.EVENT_NUMBER;

-- Review the Data Quality checks correlated to that pipeline execution.
WITH LATEST_RUN AS (
  SELECT PIPELINE_RUN_ID
  FROM EV_CARS.ANALYTICS.ORCHESTRATION_RUN_LOG
  ORDER BY STARTED_AT DESC
  LIMIT 1
)
SELECT Q.*
FROM EV_CARS.ANALYTICS.DATA_QUALITY_CHECK_RESULTS Q
JOIN LATEST_RUN L
  ON Q.PIPELINE_RUN_ID = L.PIPELINE_RUN_ID
ORDER BY Q.CHECKED_AT, Q.CHECK_ID;
