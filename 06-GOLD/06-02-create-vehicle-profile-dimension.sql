/* ============================================================================
   File: 06-02-create-vehicle-profile-dimension.sql

   Purpose:
   Create a manually refreshed profile dimension for the observed vehicle attributes.

   Scope:
   One row per distinct make, model, model year, EV type, CAFV classification, range, and reported MSRP combination. Zero MSRP values are retained as supplied and should not be treated as valid market prices without qualification.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-04
   Created by: Marco Norbiato

   Prerequisites:
   - Silver Dynamic Tables have been created.
   - WH_HIRE_ME_SNOW exists and is usable by the execution role.

   Execution order: 06-02 after 06-01
   ============================================================================ */

CREATE OR ALTER DYNAMIC TABLE EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE
  SCHEDULER = DISABLE
  WAREHOUSE = WH_HIRE_ME_SNOW
  REFRESH_MODE = FULL
  INITIALIZE = ON_SCHEDULE
AS
WITH DISTINCT_PROFILE AS (
  SELECT DISTINCT
    MAKE,
    MODEL,
    MODEL_YEAR,
    EV_TYPE,
    CAFV_TYPE,
    ELECTRIC_RANGE,
    BASE_MSRP
  FROM EV_CARS.CURATED.DT_EV_POPULATION_CURRENT
)
SELECT
  SHA2(TO_JSON(ARRAY_CONSTRUCT(
    MAKE, MODEL, MODEL_YEAR, EV_TYPE, CAFV_TYPE, ELECTRIC_RANGE, BASE_MSRP
  )), 256) AS VEHICLE_PROFILE_KEY,
  MAKE,
  MODEL,
  MODEL_YEAR,
  EV_TYPE,
  CAFV_TYPE,
  ELECTRIC_RANGE,
  BASE_MSRP
FROM DISTINCT_PROFILE;
