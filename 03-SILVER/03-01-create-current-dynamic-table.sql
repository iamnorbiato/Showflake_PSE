/* ============================================================================
   File: 03-01-create-current-dynamic-table.sql

   Purpose:
   Materialize the current valid EV record for each DOL Vehicle ID.

   Scope:
   Deduplicate valid source occurrences. Prefer the most recently ingested
   occurrence; resolve timestamp ties by source filename, content key, and
   source array index. This is arrival precedence, not business freshness.

   Refresh: Manual only; scheduler disabled. The five-minute target-lag option
   is documented in comments for a future automatic-refresh mode.
   Uses WH_HIRE_ME_SNOW and FULL refresh.
   Prerequisite: 03-00-create-parsed-dynamic-table.sql.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-03
   Created by: Marco Norbiato

   Execution order: 03-01 (after 03-00)
   ============================================================================ */

CREATE OR ALTER DYNAMIC TABLE EV_CARS.CURATED.DT_EV_POPULATION_CURRENT
  SCHEDULER = DISABLE
  WAREHOUSE = WH_HIRE_ME_SNOW
  REFRESH_MODE = FULL
  INITIALIZE = ON_SCHEDULE
  -- Future automatic mode: set SCHEDULER = ENABLE and uncomment TARGET_LAG.
  -- TARGET_LAG = '5 minutes'
AS
SELECT
  SOURCE_FILE,
  SOURCE_CONTENT_KEY,
  SOURCE_FILE_LAST_MODIFIED,
  INGESTED_AT,
  SOURCE_ROW_INDEX,
  SOURCE_SID,
  SOURCE_RECORD_ID,
  SOURCE_UPDATED_AT_EPOCH,
  SOURCE_RECORD,
  DOL_VEHICLE_ID,
  VIN_1_10,
  COUNTY,
  CITY,
  STATE,
  ZIP_CODE,
  MODEL_YEAR,
  MAKE,
  MODEL,
  EV_TYPE,
  CAFV_TYPE,
  ELECTRIC_RANGE,
  BASE_MSRP,
  LEGISLATIVE_DISTRICT,
  GEOCODED_LOCATION,
  ELECTRIC_UTILITY,
  CENSUS_TRACT,
  COMPUTED_COUNTY_REGION_ID,
  COMPUTED_CONGRESSIONAL_REGION_ID,
  COMPUTED_LEGISLATIVE_REGION_ID
FROM EV_CARS.CURATED.DT_EV_POPULATION_PARSED
WHERE IS_VALID
QUALIFY ROW_NUMBER() OVER (
  PARTITION BY DOL_VEHICLE_ID
  ORDER BY
    INGESTED_AT DESC,
    SOURCE_FILE ASC,
    SOURCE_CONTENT_KEY ASC,
    SOURCE_ROW_INDEX DESC
) = 1;
