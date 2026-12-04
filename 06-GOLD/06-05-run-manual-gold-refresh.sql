/* ============================================================================
   File: 06-05-run-manual-gold-refresh.sql

   Purpose:
   Manually refresh the three Gold Dynamic Tables after their definitions or Silver inputs change.

   Scope:
   Refresh is deliberately explicit; all Gold schedulers remain disabled. The orchestration procedure will run this same ordered refresh after Silver succeeds.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-04
   Created by: Marco Norbiato

   Prerequisites:
   - Silver Dynamic Tables have been created.
   - WH_HIRE_ME_SNOW exists and is usable by the execution role.

   Execution order: 06-05 after 06-01 through 06-03
   ============================================================================ */

ALTER DYNAMIC TABLE EV_CARS.GOLD.DT_DIM_GEOGRAPHY REFRESH;
ALTER DYNAMIC TABLE EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE REFRESH;
ALTER DYNAMIC TABLE EV_CARS.GOLD.DT_FACT_EV_POPULATION REFRESH;
