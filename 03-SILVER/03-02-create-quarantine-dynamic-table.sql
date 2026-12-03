/* ============================================================================
   File: 03-02-create-quarantine-dynamic-table.sql

   Purpose:
   Materialize invalid or schema-incompatible EV source occurrences for review.

   Scope:
   Preserve source payload, lineage, parsed attributes where available, and all
   validation reason codes. Valid duplicate losers are not quarantined.

   Refresh: Manual only; scheduler disabled. The five-minute target-lag option
   is documented in comments for a future automatic-refresh mode.
   Uses WH_HIRE_ME_SNOW and FULL refresh.
   Prerequisite: 03-00-create-parsed-dynamic-table.sql and
   EV_CARS.QUARANTINE schema.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-03
   Created by: Marco Norbiato

   Execution order: 03-02 (after 03-00)
   ============================================================================ */

CREATE OR ALTER DYNAMIC TABLE EV_CARS.QUARANTINE.DT_EV_POPULATION_INVALID
  SCHEDULER = DISABLE
  WAREHOUSE = WH_HIRE_ME_SNOW
  REFRESH_MODE = FULL
  INITIALIZE = ON_SCHEDULE
  -- Future automatic mode: set SCHEDULER = ENABLE and uncomment TARGET_LAG.
  -- TARGET_LAG = '5 minutes'
AS
SELECT *
FROM EV_CARS.CURATED.DT_EV_POPULATION_PARSED
WHERE NOT IS_VALID;
