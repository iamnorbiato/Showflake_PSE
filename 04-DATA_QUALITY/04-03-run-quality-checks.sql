/* ============================================================================
   File: 04-03-run-quality-checks.sql

   Purpose:
   Execute the Data Quality V-0 checks after the Silver refresh.

   Scope:
   Calls the SQL procedure once. The procedure generates a run ID when called
   without one; a future pipeline executor can pass its shared run ID instead.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-03
   Created by: Marco Norbiato

   Prerequisites:
   - Bronze and Silver objects exist.
   - Silver Dynamic Tables were manually refreshed after the latest Bronze load.
   - 04-00 through 04-02 completed successfully.

   Execution order: 04-03 (manual V-0 invocation)
   ============================================================================ */

CALL EV_CARS.ANALYTICS.SP_RUN_DATA_QUALITY();
