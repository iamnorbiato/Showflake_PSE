/* ============================================================================
   File: 00-Foundation.sql

   Purpose:
   Create the isolated Snowflake foundation for the EV Population data
   engineering exercise.

   Scope:
   Resource monitor, virtual warehouse, database, and core medallion schemas.
   File formats, stages, roles, grants, and data-layer objects are defined in
   separate scripts in this directory or in later project families.

   Dataset: ElectricVehiclePopulationData.json
   Dataset source: https://catalog.data.gov/dataset/electric-vehicle-population-data

   Created at: 2026-12-03
   Created by: Marco Norbiato

   Execution order: 00
   ============================================================================ */

-- Isolate and cap compute credit consumption for this exercise.
CREATE RESOURCE MONITOR IF NOT EXISTS RM_HIRE_ME_SNOW
  WITH CREDIT_QUOTA = 10
  FREQUENCY = MONTHLY
  START_TIMESTAMP = IMMEDIATELY
  TRIGGERS
    ON 50 PERCENT DO NOTIFY
    ON 80 PERCENT DO NOTIFY
    ON 100 PERCENT DO SUSPEND_IMMEDIATE;

-- Dedicated, auto-suspending compute for the exercise.
CREATE WAREHOUSE IF NOT EXISTS WH_HIRE_ME_SNOW
  WAREHOUSE_SIZE = XSMALL
  AUTO_SUSPEND = 60
  AUTO_RESUME = TRUE
  INITIALLY_SUSPENDED = TRUE
  RESOURCE_MONITOR = RM_HIRE_ME_SNOW
  COMMENT = 'Warehouse for the EV Population technical data engineering exercise';

-- Isolated database for all challenge objects.
CREATE DATABASE IF NOT EXISTS EV_CARS
  COMMENT = 'EV Population technical data engineering exercise';

-- Core medallion schemas: Bronze, Silver, and Gold.
CREATE SCHEMA IF NOT EXISTS EV_CARS.RAW
  COMMENT = 'Bronze layer: source-aligned raw data';

CREATE SCHEMA IF NOT EXISTS EV_CARS.CURATED
  COMMENT = 'Silver layer: cleansed and validated data';

CREATE SCHEMA IF NOT EXISTS EV_CARS.ANALYTICS
  COMMENT = 'Gold layer: business-ready facts, dimensions, and aggregates';

CREATE SCHEMA IF NOT EXISTS EV_CARS.ANALYTICS
  COMMENT = 'Gold layer: business-ready facts, dimensions, and aggregates';

CREATE SCHEMA IF NOT EXISTS EV_CARS.QUARANTINE
  COMMENT = 'Invalid or incompatible source records retained for data-quality review';

CREATE SCHEMA IF NOT EXISTS EV_CARS.GOLD
  COMMENT = 'Business-ready EV Population facts, dimensions, and aggregates';
