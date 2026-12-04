/* ============================================================================
   File: 06-01-create-geography-dimension.sql

   Purpose:
   Create a manually refreshed geography dimension from the Silver current population.

   Scope:
   One row per distinct administrative/geographic descriptor combination. A deterministic SHA-256 key preserves nulls and is reused by the fact.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-04
   Created by: Marco Norbiato

   Prerequisites:
   - Silver Dynamic Tables have been created.
   - WH_HIRE_ME_SNOW exists and is usable by the execution role.

   Execution order: 06-01 after 06-00
   ============================================================================ */

CREATE OR ALTER DYNAMIC TABLE EV_CARS.GOLD.DT_DIM_GEOGRAPHY
  SCHEDULER = DISABLE
  WAREHOUSE = WH_HIRE_ME_SNOW
  REFRESH_MODE = FULL
  INITIALIZE = ON_SCHEDULE
AS
WITH DISTINCT_GEOGRAPHY AS (
  SELECT DISTINCT
    STATE,
    COUNTY,
    CITY,
    ZIP_CODE,
    LEGISLATIVE_DISTRICT,
    ELECTRIC_UTILITY,
    CENSUS_TRACT,
    COMPUTED_COUNTY_REGION_ID,
    COMPUTED_CONGRESSIONAL_REGION_ID,
    COMPUTED_LEGISLATIVE_REGION_ID
  FROM EV_CARS.CURATED.DT_EV_POPULATION_CURRENT
)
SELECT
  SHA2(TO_JSON(ARRAY_CONSTRUCT(
    STATE, COUNTY, CITY, ZIP_CODE, LEGISLATIVE_DISTRICT,
    ELECTRIC_UTILITY, CENSUS_TRACT, COMPUTED_COUNTY_REGION_ID,
    COMPUTED_CONGRESSIONAL_REGION_ID, COMPUTED_LEGISLATIVE_REGION_ID
  )), 256) AS GEO_KEY,
  STATE,
  COUNTY,
  CITY,
  ZIP_CODE,
  LEGISLATIVE_DISTRICT,
  ELECTRIC_UTILITY,
  CENSUS_TRACT,
  COMPUTED_COUNTY_REGION_ID,
  COMPUTED_CONGRESSIONAL_REGION_ID,
  COMPUTED_LEGISLATIVE_REGION_ID
FROM DISTINCT_GEOGRAPHY;
