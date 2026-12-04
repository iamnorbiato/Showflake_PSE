/* ============================================================================
   File: 05-03-run-pipeline-manually.sql

   Purpose:
   Start one pipeline execution on demand and wait for the Task run to finish.

   Scope:
   This command does not resume the Task or activate its daily schedule.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-04
   Created by: Marco Norbiato

   Prerequisites:
   - 05-00 through 05-02 have completed.
   - The executing role has task and warehouse privileges.

   Execution order: 05-03 (manual run after the source file is staged)
   ============================================================================ */

EXECUTE TASK EV_CARS.ANALYTICS.TASK_RUN_EV_POPULATION_PIPELINE AWAIT;
