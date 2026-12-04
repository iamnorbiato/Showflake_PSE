/* ============================================================================
   File: 06-06-review-gold-results.sql

   Purpose:
   Review Gold row counts, dimension coverage, and the business-ready aggregates.

   Scope:
   Provides focused validation queries for manual review after refresh.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-04
   Created by: Marco Norbiato

   Prerequisites:
   - Silver Dynamic Tables have been created.
   - WH_HIRE_ME_SNOW exists and is usable by the execution role.

   Execution order: 06-06 after 06-05
   ============================================================================ */

-- Compare Silver current winners with the Gold fact grain.
SELECT 'SILVER_CURRENT' AS LAYER, COUNT(*) AS ROW_COUNT
FROM EV_CARS.CURATED.DT_EV_POPULATION_CURRENT
UNION ALL
SELECT 'GOLD_FACT', COUNT(*)
FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION;

-- Confirm fact-to-dimension coverage; expected result is zero missing references.
SELECT
  COUNT_IF(G.GEO_KEY IS NULL) AS MISSING_GEOGRAPHY_KEYS,
  COUNT_IF(V.VEHICLE_PROFILE_KEY IS NULL) AS MISSING_VEHICLE_PROFILE_KEYS
FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
LEFT JOIN EV_CARS.GOLD.DT_DIM_GEOGRAPHY G ON F.GEO_KEY = G.GEO_KEY
LEFT JOIN EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE V
  ON F.VEHICLE_PROFILE_KEY = V.VEHICLE_PROFILE_KEY;

SELECT * FROM EV_CARS.GOLD.V_EV_POPULATION_BY_GEOGRAPHY
ORDER BY VEHICLE_COUNT DESC;
SELECT * FROM EV_CARS.GOLD.V_EV_TYPE_MIX_BY_GEOGRAPHY
ORDER BY STATE, COUNTY, CITY, EV_TYPE;
SELECT * FROM EV_CARS.GOLD.V_EV_MAKE_MODEL_YEAR
ORDER BY VEHICLE_COUNT DESC;
SELECT * FROM EV_CARS.GOLD.V_CAFV_CLASSIFICATION_BY_GEOGRAPHY
ORDER BY STATE, VEHICLE_COUNT DESC;
