/* ============================================================================
   File: 04-02-create-quality-dashboard-view.sql

   Purpose:
   Provide a stable latest-run result set for the Data Quality dashboard.

   Scope:
   Expose all check results from the most recent run. Historical executions
   remain available in DATA_QUALITY_CHECK_RESULTS.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-03
   Created by: Marco Norbiato

   Prerequisites:
   - 04-00-create-quality-results-table.sql has completed.

   Execution order: 04-02 (after 04-00)
   ============================================================================ */

CREATE OR REPLACE VIEW EV_CARS.ANALYTICS.V_DATA_QUALITY_DASHBOARD
COMMENT = 'Latest Data Quality check outcomes for SQL review and Streamlit'
AS
WITH LATEST_RUN AS (
  SELECT PIPELINE_RUN_ID
  FROM EV_CARS.ANALYTICS.DATA_QUALITY_CHECK_RESULTS
  GROUP BY PIPELINE_RUN_ID
  ORDER BY MAX(CHECKED_AT) DESC, PIPELINE_RUN_ID DESC
  LIMIT 1
)
SELECT R.*
FROM EV_CARS.ANALYTICS.DATA_QUALITY_CHECK_RESULTS R
JOIN LATEST_RUN L
  ON R.PIPELINE_RUN_ID = L.PIPELINE_RUN_ID;
