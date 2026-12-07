/* ============================================================================
   File: 08-00-create-sharing-schema.sql

   Purpose:
   Create a dedicated schema for secure views that form the share boundary.

   Scope:
   Keep consumer-facing views separate from the internal Gold models.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-07
   Created by: Marco Norbiato

   Prerequisites:
   - EV_CARS exists.
   - The execution role can create schemas in EV_CARS.

   Execution order: 08-00 (before 08-01 through 08-03)
   ============================================================================ */

CREATE SCHEMA IF NOT EXISTS EV_CARS.SHARING
  COMMENT = 'Consumer-facing secure views for the EV Population data share';
