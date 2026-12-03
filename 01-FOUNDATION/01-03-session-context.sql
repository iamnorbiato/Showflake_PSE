/* ============================================================================
   File: 03-session-context.sql

   Purpose:
   Set the Snowflake session context used by subsequent development scripts.

   Scope:
   Select the exercise warehouse, database, and default schema.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-03
   Created by: Marco Norbiato

   Execution order: 03 (after foundation objects exist)
   ============================================================================ */

USE WAREHOUSE WH_HIRE_ME_SNOW;
USE DATABASE EV_CARS;
USE SCHEMA RAW;
