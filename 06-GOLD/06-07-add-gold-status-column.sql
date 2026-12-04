/* ============================================================================
   File: 06-07-add-gold-status-column.sql

   Purpose:
   Add a Gold step status to existing orchestration run records.

   Scope:
   Additive schema migration for the control table created by 05-00. Existing
   rows remain intact; their GOLD_STATUS is NULL because Gold was not yet part
   of those executions.

   Created at: 2026-12-04
   Created by: Marco Norbiato

   Prerequisites:
   - 05-00-create-orchestration-control-tables.sql has completed.

   Execution order: 06-07 (after 06-06; before 06-08 and 06-09)
   ============================================================================ */

ALTER TABLE EV_CARS.ANALYTICS.ORCHESTRATION_RUN_LOG
  ADD COLUMN IF NOT EXISTS GOLD_STATUS VARCHAR;
