/* ============================================================================
   File: 06-03-create-ev-population-fact.sql

   Purpose:
   Create the Gold fact at one row per current valid DOL Vehicle ID.

   Scope:
   Retains source lineage and derives the same natural descriptor hashes as the dimensions. Dimension joins are not used to build the fact, so a missing dimension member remains detectable by Data Quality instead of silently dropping a vehicle.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-04
   Created by: Marco Norbiato

   Prerequisites:
   - Silver Dynamic Tables have been created.
   - WH_HIRE_ME_SNOW exists and is usable by the execution role.

   Execution order: 06-03 after dimensions
   ============================================================================ */

CREATE OR ALTER DYNAMIC TABLE EV_CARS.GOLD.DT_FACT_EV_POPULATION
  SCHEDULER = DISABLE
  WAREHOUSE = WH_HIRE_ME_SNOW
  REFRESH_MODE = FULL
  INITIALIZE = ON_SCHEDULE
AS
SELECT
  C.DOL_VEHICLE_ID,
  SHA2(TO_JSON(ARRAY_CONSTRUCT(
    C.STATE, C.COUNTY, C.CITY, C.ZIP_CODE, C.LEGISLATIVE_DISTRICT,
    C.ELECTRIC_UTILITY, C.CENSUS_TRACT, C.COMPUTED_COUNTY_REGION_ID,
    C.COMPUTED_CONGRESSIONAL_REGION_ID, C.COMPUTED_LEGISLATIVE_REGION_ID
  )), 256) AS GEO_KEY,
  SHA2(TO_JSON(ARRAY_CONSTRUCT(
    C.MAKE, C.MODEL, C.MODEL_YEAR, C.EV_TYPE, C.CAFV_TYPE,
    C.ELECTRIC_RANGE, C.BASE_MSRP
  )), 256) AS VEHICLE_PROFILE_KEY,
  1 AS VEHICLE_COUNT,
  C.ELECTRIC_RANGE,
  C.BASE_MSRP,
  C.GEOCODED_LOCATION,
  C.SOURCE_FILE,
  C.SOURCE_CONTENT_KEY,
  C.SOURCE_FILE_LAST_MODIFIED,
  C.INGESTED_AT,
  C.SOURCE_ROW_INDEX,
  C.SOURCE_SID,
  C.SOURCE_RECORD_ID,
  C.SOURCE_UPDATED_AT_EPOCH
FROM EV_CARS.CURATED.DT_EV_POPULATION_CURRENT C;
