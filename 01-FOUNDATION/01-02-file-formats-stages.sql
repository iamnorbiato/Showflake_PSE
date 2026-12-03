/* ============================================================================
   File: 02-file-formats-stages.sql

   Purpose:
   Define reusable file formats and the generic internal stage for source files.

   Scope:
   JSON file format for the current EV dataset and a format-neutral stage.
   The stage can hold files of different types; each load/query specifies the
   appropriate file format. The current challenge input is JSON.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-03
   Created by: Marco Norbiato

   Execution order: 02 (after 00-Foundation.sql)
   ============================================================================ */

CREATE FILE FORMAT IF NOT EXISTS EV_CARS.RAW.FF_EV_CARS_JSON
  TYPE = JSON
  COMMENT = 'JSON file format for EV Population source data';

CREATE STAGE IF NOT EXISTS EV_CARS.RAW.STG_EV_CARS_RAW
  COMMENT = 'Generic internal stage for EV Population source files';
