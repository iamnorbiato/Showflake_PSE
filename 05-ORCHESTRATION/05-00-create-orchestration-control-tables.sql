/* ============================================================================
   File: 05-00-create-orchestration-control-tables.sql

   Purpose:
   Create pipeline-level run and event logs for the EV Population workflow.

   Scope:
   Keep one orchestration run ID across the executor and Data Quality, while
   retaining the independent Bronze run ID as a child-run reference. These
   tables record execution metadata only; they do not store or transform EV data.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-04
   Created by: Marco Norbiato

   Prerequisites:
   - EV_CARS.ANALYTICS schema exists.

   Execution order: 05-00 (before creating the executor procedure)
   ============================================================================ */

CREATE TABLE IF NOT EXISTS EV_CARS.ANALYTICS.ORCHESTRATION_RUN_LOG (
  PIPELINE_RUN_ID       VARCHAR       NOT NULL,
  PIPELINE_NAME         VARCHAR       NOT NULL,
  RUN_STATUS            VARCHAR       NOT NULL,
  STARTED_AT            TIMESTAMP_LTZ NOT NULL,
  FINISHED_AT           TIMESTAMP_LTZ,
  BRONZE_RUN_ID         VARCHAR,
  BRONZE_STATUS         VARCHAR,
  SILVER_STATUS         VARCHAR,
  DATA_QUALITY_STATUS   VARCHAR,
  RESULT_DETAILS        VARIANT,
  ERROR_MESSAGE         VARCHAR
)
COMMENT = 'One top-level execution record for the manually triggered EV Population pipeline';

CREATE TABLE IF NOT EXISTS EV_CARS.ANALYTICS.ORCHESTRATION_EVENT_LOG (
  PIPELINE_RUN_ID VARCHAR       NOT NULL,
  EVENT_NUMBER    NUMBER(38, 0) NOT NULL,
  STEP_NAME       VARCHAR       NOT NULL,
  EVENT_STATUS    VARCHAR       NOT NULL,
  EVENT_AT        TIMESTAMP_LTZ NOT NULL,
  DETAILS         VARIANT
)
COMMENT = 'Ordered step events for the EV Population orchestration run';
