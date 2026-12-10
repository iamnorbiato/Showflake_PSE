/* ============================================================================
   File: 03-05-run-manual-silver-refresh.sql

   Purpose:
   Manually initialize or refresh the Silver Dynamic Table pipeline.

   Scope:
   Refresh the parsed, current, and invalid-record Dynamic Tables together.
   No Snowflake objects are created or altered by this statement.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-03
   Created by: Marco Norbiato

   Prerequisites:
   Silver Dynamic Tables 03-00 through 03-02 have been created successfully.
   New or updated Bronze data is available.

   Execution order: 03-05 (run manually after a Bronze load)
   ============================================================================ */

ALTER DYNAMIC TABLE EV_CARS.CURATED.DT_EV_POPULATION_PARSED REFRESH;
ALTER DYNAMIC TABLE EV_CARS.CURATED.DT_EV_POPULATION_CURRENT REFRESH;
ALTER DYNAMIC TABLE EV_CARS.QUARANTINE.DT_EV_POPULATION_INVALID REFRESH;



ALTER DYNAMIC TABLE EV_CARS.CURATED.DT_EV_POPULATION_CURRENT REFRESH;