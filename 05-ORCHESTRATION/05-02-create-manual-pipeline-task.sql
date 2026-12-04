/* ============================================================================
   File: 05-02-create-manual-pipeline-task.sql

   Purpose:
   Define one Snowflake Task as the on-demand entry point for the pipeline.

   Scope:
   The task has a daily schedule definition as a placeholder, but is explicitly
   suspended. It will not run automatically. A user can trigger one execution
   manually with EXECUTE TASK; automatic scheduling requires a later RESUME.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-04
   Created by: Marco Norbiato

   Prerequisites:
   - SP_RUN_EV_POPULATION_PIPELINE exists.
   - WH_HIRE_ME_SNOW exists and is usable by the task owner role.

   Execution order: 05-02 (after 05-01)
   ============================================================================ */

CREATE OR REPLACE TASK EV_CARS.ANALYTICS.TASK_RUN_EV_POPULATION_PIPELINE
  WAREHOUSE = WH_HIRE_ME_SNOW
  SCHEDULE = 'USING CRON 0 0 * * * America/Sao_Paulo'
  COMMENT = 'Daily schedule is a placeholder; task remains suspended for manual runs'
AS
  CALL EV_CARS.ANALYTICS.SP_RUN_EV_POPULATION_PIPELINE();

-- CREATE TASK starts suspended. Keep this explicit so the schedule stays unused.
ALTER TASK EV_CARS.ANALYTICS.TASK_RUN_EV_POPULATION_PIPELINE SUSPEND;
