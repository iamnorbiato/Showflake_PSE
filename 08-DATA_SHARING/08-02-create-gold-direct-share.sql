/* ============================================================================
   File: 08-02-create-gold-direct-share.sql

   Purpose:
   Create a direct share containing only the approved secure aggregate views.

   Scope:
   Grant database/schema visibility and SELECT on the four consumer-facing
   secure views. The share is not attached to a consumer account here because
   the consumer account locator is specific to the intended recipient.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-07
   Created by: Marco Norbiato

   Prerequisites:
   - 08-01-create-secure-gold-views.sql has completed.
   - The execution role is ACCOUNTADMIN or has CREATE SHARE and the required
     grant authority on EV_CARS.
   - Provider sharing is enabled for the Snowflake account.

   Execution order: 08-02 (after 08-01; before 08-03)
   ============================================================================ */

CREATE SHARE IF NOT EXISTS EV_CARS_GOLD_AGGREGATES_SHARE
  SECURE_OBJECTS_ONLY = FALSE
  COMMENT = 'Read-only share of selected EV Population Gold aggregates';

GRANT USAGE ON DATABASE EV_CARS
  TO SHARE EV_CARS_GOLD_AGGREGATES_SHARE;

GRANT USAGE ON SCHEMA EV_CARS.SHARING
  TO SHARE EV_CARS_GOLD_AGGREGATES_SHARE;

GRANT SELECT ON VIEW EV_CARS.SHARING.V_EV_POPULATION_BY_GEOGRAPHY
  TO SHARE EV_CARS_GOLD_AGGREGATES_SHARE;

GRANT SELECT ON VIEW EV_CARS.SHARING.V_EV_TYPE_MIX_BY_GEOGRAPHY
  TO SHARE EV_CARS_GOLD_AGGREGATES_SHARE;

GRANT SELECT ON VIEW EV_CARS.SHARING.V_EV_MAKE_MODEL_YEAR
  TO SHARE EV_CARS_GOLD_AGGREGATES_SHARE;

GRANT SELECT ON VIEW EV_CARS.SHARING.V_CAFV_CLASSIFICATION_BY_GEOGRAPHY
  TO SHARE EV_CARS_GOLD_AGGREGATES_SHARE;
