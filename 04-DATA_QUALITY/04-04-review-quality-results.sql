/* ============================================================================
   File: 04-04-review-quality-results.sql

   Purpose:
   Review current Data Quality outcomes, detailed metrics, and run history.

   Scope:
   Read-only queries for DBeaver/Snowsight validation and Streamlit development.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-03
   Created by: Marco Norbiato

   Prerequisites:
   04-03-run-quality-checks.sql has completed successfully.

   Execution order: 04-04 (after 04-03)
   ============================================================================ */

-- Summary counts for the most recent run, suitable for dashboard KPI cards.
SELECT
  PIPELINE_RUN_ID,
  COUNT(*) AS CHECK_COUNT,
  COALESCE(COUNT_IF(STATUS = 'PASS'), 0) AS PASS_COUNT,
  COALESCE(COUNT_IF(STATUS = 'WARN'), 0) AS WARN_COUNT,
  COALESCE(COUNT_IF(STATUS = 'FAIL'), 0) AS FAIL_COUNT,
  COALESCE(COUNT_IF(STATUS = 'NOT_APPLICABLE'), 0) AS NOT_APPLICABLE_COUNT,
  COALESCE(COUNT_IF(STATUS = 'NOT_CONFIGURED'), 0) AS NOT_CONFIGURED_COUNT
FROM EV_CARS.ANALYTICS.V_DATA_QUALITY_DASHBOARD
GROUP BY PIPELINE_RUN_ID;

-- Detailed check results for the latest run.
SELECT
  CHECK_ID,
  CHECK_NAME,
  CATEGORY,
  DATA_LAYER,
  SEVERITY,
  STATUS,
  OBSERVED_VALUE,
  EXPECTED_VALUE,
  ISSUE_COUNT,
  CHECKED_AT,
  DETAILS
FROM EV_CARS.ANALYTICS.V_DATA_QUALITY_DASHBOARD
ORDER BY
  IFF(STATUS = 'FAIL', 1, IFF(STATUS = 'WARN', 2, 3)),
  CATEGORY,
  CHECK_ID;

-- Historical check outcomes for trend charts and run-to-run comparisons.
SELECT
  PIPELINE_RUN_ID,
  CHECK_ID,
  CATEGORY,
  STATUS,
  OBSERVED_VALUE,
  EXPECTED_VALUE,
  ISSUE_COUNT,
  CHECKED_AT
FROM EV_CARS.ANALYTICS.DATA_QUALITY_CHECK_RESULTS
ORDER BY CHECKED_AT DESC, PIPELINE_RUN_ID, CHECK_ID;
