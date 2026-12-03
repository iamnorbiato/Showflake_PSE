/* ============================================================================
   File: 02-00-create-raw-table.sql

   Purpose:
   Create the Bronze table that stores each complete source JSON document.

   Scope:
   Define the source filename, ingestion timestamp, and unmodified VARIANT
   payload. This is the first Bronze object required by the following scripts.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-03
   Created by: Marco Norbiato

   Execution order: 02-00
   ============================================================================ */

CREATE TABLE IF NOT EXISTS EV_CARS.RAW.RAW_EV_POPULATION_DOCUMENT (
  SOURCE_FILE  VARCHAR       NOT NULL,
  INGESTED_AT  TIMESTAMP_LTZ NOT NULL DEFAULT CURRENT_TIMESTAMP(),
  RAW_DOCUMENT VARIANT       NOT NULL
)
COMMENT = 'Unmodified source JSON documents for the EV Population dataset';
