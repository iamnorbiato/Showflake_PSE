/* ============================================================================
   File: 04-00-create-quality-results-table.sql

   Purpose:
   Store queryable, run-level Data Quality results for SQL and Streamlit.

   Scope:
   Create an append-only result table. One row represents one check in one
   pipeline execution; this file does not run checks or modify source data.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-03
   Created by: Marco Norbiato

   Prerequisites:
   - EV_CARS.ANALYTICS exists.

   Execution order: 04-00
   ============================================================================ */

CREATE TABLE IF NOT EXISTS EV_CARS.ANALYTICS.DATA_QUALITY_CHECK_RESULTS (
  PIPELINE_RUN_ID VARCHAR       NOT NULL,
  CHECK_ID        VARCHAR       NOT NULL,
  CHECK_NAME      VARCHAR       NOT NULL,
  CATEGORY        VARCHAR       NOT NULL,
  DATA_LAYER      VARCHAR       NOT NULL,
  SEVERITY        VARCHAR       NOT NULL,
  STATUS          VARCHAR       NOT NULL,
  OBSERVED_VALUE  NUMBER(38, 6),
  EXPECTED_VALUE  NUMBER(38, 6),
  ISSUE_COUNT     NUMBER(38, 0),
  CHECKED_AT      TIMESTAMP_LTZ NOT NULL DEFAULT CURRENT_TIMESTAMP(),
  DETAILS         VARIANT
)
COMMENT = 'Append-only per-check Data Quality metrics keyed by pipeline run ID';
