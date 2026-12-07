/* ============================================================================
   File: 09-01-review-semantic-view.sql

   Purpose:
   Inspect the created semantic view and its declared dimensions and metrics.

   Scope:
   Read-only metadata review; does not call Cortex Analyst or execute an LLM.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-07
   Created by: Marco Norbiato

   Prerequisites:
   - 09-00-create-ev-population-semantic-view.sql has completed.

   Execution order: 09-01 after 09-00; before 09-02
   ============================================================================ */

SHOW SEMANTIC VIEWS LIKE 'SV_EV_POPULATION_INTELLIGENCE'
  IN SCHEMA EV_CARS.GOLD;

DESCRIBE SEMANTIC VIEW EV_CARS.GOLD.SV_EV_POPULATION_INTELLIGENCE;

SHOW SEMANTIC DIMENSIONS IN EV_CARS.GOLD.SV_EV_POPULATION_INTELLIGENCE;

SHOW SEMANTIC METRICS IN EV_CARS.GOLD.SV_EV_POPULATION_INTELLIGENCE;
