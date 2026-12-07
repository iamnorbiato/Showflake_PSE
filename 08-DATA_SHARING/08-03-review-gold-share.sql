/* ============================================================================
   File: 08-03-review-gold-share.sql

   Purpose:
   Review the secure views and object grants in the Gold aggregates share.

   Scope:
   Confirm the share exists, contains the expected privileges, and each secure
   view returns data. Consumer-side access is not tested by these statements.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-07
   Created by: Marco Norbiato

   Prerequisites:
   - 08-02-create-gold-direct-share.sql has completed.

   Execution order: 08-03 (after 08-02)
   ============================================================================ */

SHOW SHARES LIKE 'EV_CARS_GOLD_AGGREGATES_SHARE';

SHOW GRANTS TO SHARE EV_CARS_GOLD_AGGREGATES_SHARE;

-- Verify all published views are secure.
SELECT
  TABLE_NAME,
  IS_SECURE
FROM EV_CARS.INFORMATION_SCHEMA.VIEWS
WHERE TABLE_SCHEMA = 'SHARING'
  AND TABLE_NAME IN (
    'V_EV_POPULATION_BY_GEOGRAPHY',
    'V_EV_TYPE_MIX_BY_GEOGRAPHY',
    'V_EV_MAKE_MODEL_YEAR',
    'V_CAFV_CLASSIFICATION_BY_GEOGRAPHY'
  )
ORDER BY TABLE_NAME;

-- Check that each consumer-facing view returns rows.
SELECT 'V_EV_POPULATION_BY_GEOGRAPHY' AS VIEW_NAME, COUNT(*) AS ROW_COUNT
FROM EV_CARS.SHARING.V_EV_POPULATION_BY_GEOGRAPHY
UNION ALL
SELECT 'V_EV_TYPE_MIX_BY_GEOGRAPHY', COUNT(*)
FROM EV_CARS.SHARING.V_EV_TYPE_MIX_BY_GEOGRAPHY
UNION ALL
SELECT 'V_EV_MAKE_MODEL_YEAR', COUNT(*)
FROM EV_CARS.SHARING.V_EV_MAKE_MODEL_YEAR
UNION ALL
SELECT 'V_CAFV_CLASSIFICATION_BY_GEOGRAPHY', COUNT(*)
FROM EV_CARS.SHARING.V_CAFV_CLASSIFICATION_BY_GEOGRAPHY;
