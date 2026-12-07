/* ============================================================================
   File: 09-04-review-ev-population-agent.sql

   Purpose:
   Confirm the EV Population Cortex Agent object and inspect its saved
   configuration metadata.

   Scope:
   Read-only metadata review. It does not run the Agent or call an LLM.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-07
   Created by: Marco Norbiato

   Prerequisites:
   - 09-03-create-ev-population-agent.sql has completed.

   Execution order: 09-04 after 09-03
   ============================================================================ */

SHOW AGENTS LIKE 'AGT_EV_POPULATION_INTELLIGENCE'
  IN SCHEMA EV_CARS.ANALYTICS;

DESCRIBE AGENT EV_CARS.ANALYTICS.AGT_EV_POPULATION_INTELLIGENCE;
