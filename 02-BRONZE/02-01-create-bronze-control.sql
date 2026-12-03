/* ============================================================================
   File: 02-01-create-bronze-control.sql

   Purpose:
   Add file-level ingestion metadata and create the Bronze run and event logs.

   Scope:
   Preserve the existing RAW_DOCUMENT payload. Add metadata columns only;
   create append-only tables for execution and step-level audit history.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-03
   Created by: Marco Norbiato

   Prerequisites:
   - Foundation through 01-03-session-context.sql is applied.
   - RAW_EV_POPULATION_DOCUMENT exists from 02-00-create-raw-table.sql.
   - The source JSON must be in STG_EV_CARS_RAW before the procedure is called.

   Execution order: 02-01 (after 02-00-create-raw-table.sql)
   ============================================================================ */

ALTER TABLE EV_CARS.RAW.RAW_EV_POPULATION_DOCUMENT
  ADD COLUMN IF NOT EXISTS SOURCE_CONTENT_KEY VARCHAR;

ALTER TABLE EV_CARS.RAW.RAW_EV_POPULATION_DOCUMENT
  ADD COLUMN IF NOT EXISTS SOURCE_FILE_LAST_MODIFIED TIMESTAMP_NTZ;

ALTER TABLE EV_CARS.RAW.RAW_EV_POPULATION_DOCUMENT
  ADD COLUMN IF NOT EXISTS SOURCE_RECORD_COUNT NUMBER(38, 0);

ALTER TABLE EV_CARS.RAW.RAW_EV_POPULATION_DOCUMENT
  ADD COLUMN IF NOT EXISTS SOURCE_COLUMN_COUNT NUMBER(38, 0);

CREATE TABLE IF NOT EXISTS EV_CARS.RAW.BRONZE_PIPELINE_RUN_LOG (
  RUN_ID                    VARCHAR       NOT NULL,
  PIPELINE_NAME             VARCHAR       NOT NULL,
  PROCEDURE_NAME            VARCHAR       NOT NULL,
  SOURCE_FILE               VARCHAR,
  SOURCE_CONTENT_KEY        VARCHAR,
  SOURCE_FILE_LAST_MODIFIED TIMESTAMP_NTZ,
  RUN_STATUS                VARCHAR       NOT NULL,
  STARTED_AT                TIMESTAMP_LTZ NOT NULL,
  FINISHED_AT               TIMESTAMP_LTZ,
  EXPECTED_RECORD_COUNT     NUMBER(38, 0),
  ACTUAL_RECORD_COUNT       NUMBER(38, 0),
  EXPECTED_COLUMN_COUNT     NUMBER(38, 0),
  ACTUAL_COLUMN_COUNT       NUMBER(38, 0),
  BRONZE_DOCUMENT_COUNT     NUMBER(38, 0),
  BRONZE_ROWS_INSERTED      NUMBER(38, 0),
  RECONCILIATION_STATUS     VARCHAR,
  ERROR_MESSAGE             VARCHAR
)
COMMENT = 'One audit record per manually triggered Bronze ingestion run';

ALTER TABLE EV_CARS.RAW.BRONZE_PIPELINE_RUN_LOG
  ADD COLUMN IF NOT EXISTS SOURCE_FILE_LAST_MODIFIED TIMESTAMP_NTZ;

CREATE TABLE IF NOT EXISTS EV_CARS.RAW.BRONZE_PIPELINE_EVENT_LOG (
  RUN_ID       VARCHAR       NOT NULL,
  EVENT_NUMBER NUMBER(38, 0) NOT NULL,
  EVENT_NAME   VARCHAR       NOT NULL,
  EVENT_STATUS VARCHAR       NOT NULL,
  EVENT_AT     TIMESTAMP_LTZ NOT NULL,
  DETAILS      VARIANT
)
COMMENT = 'Step-level events for the manually triggered Bronze ingestion pipeline';
