/* ============================================================================
   File: 07-02-review-iceberg-results.sql

   Purpose:
   Reconcile current Iceberg versions with Gold and inspect vehicle history.

   Scope:
   Check row counts, one current version per vehicle, valid intervals, Gold
   coverage, and the recorded state timeline for a selected DOL_VEHICLE_ID.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-04
   Created by: Marco Norbiato

   Prerequisites:
   - 07-01-merge-gold-population-into-iceberg.sql has completed.

   Execution order: 07-02 (after 07-01)
   ============================================================================ */

-- Compare current Silver and Gold counts with the current Iceberg version count.
SELECT 'SILVER_CURRENT' AS DATA_LAYER, COUNT(*) AS ROW_COUNT
FROM EV_CARS.CURATED.DT_EV_POPULATION_CURRENT
UNION ALL
SELECT 'GOLD_FACT', COUNT(*)
FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION
UNION ALL
SELECT 'ICEBERG_CURRENT', COUNT_IF(IS_CURRENT)
FROM EV_CARS.GOLD.ICEBERG_EV_POPULATION;

-- Review total version count and confirm no vehicle has multiple current versions.
SELECT
  COUNT(*) AS TOTAL_VERSIONS,
  COUNT(DISTINCT DOL_VEHICLE_ID) AS DISTINCT_VEHICLES,
  COUNT_IF(DOL_VEHICLE_ID IS NULL) AS NULL_VEHICLE_IDS,
  COUNT_IF(IS_CURRENT) AS CURRENT_VERSIONS,
  COUNT_IF(NOT IS_CURRENT) AS CLOSED_VERSIONS
FROM EV_CARS.GOLD.ICEBERG_EV_POPULATION;

SELECT DOL_VEHICLE_ID, COUNT_IF(IS_CURRENT) AS CURRENT_VERSION_COUNT
FROM EV_CARS.GOLD.ICEBERG_EV_POPULATION
GROUP BY DOL_VEHICLE_ID
HAVING COUNT_IF(IS_CURRENT) <> 1;

-- Closed intervals should have an end time no earlier than their start time.
SELECT COUNT(*) AS INVALID_CLOSED_INTERVALS
FROM EV_CARS.GOLD.ICEBERG_EV_POPULATION
WHERE NOT IS_CURRENT
  AND (VALID_TO IS NULL OR VALID_TO < VALID_FROM);

-- Confirm every current Gold row has a current Iceberg version.
SELECT COUNT(*) AS GOLD_ROWS_MISSING_FROM_ICEBERG_CURRENT
FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION G
LEFT JOIN EV_CARS.GOLD.ICEBERG_EV_POPULATION I
  ON G.DOL_VEHICLE_ID = I.DOL_VEHICLE_ID
 AND I.IS_CURRENT = TRUE
WHERE I.DOL_VEHICLE_ID IS NULL;

-- Inspect all recorded versions for one vehicle; replace the example ID.
SELECT
  DOL_VEHICLE_ID,
  STATE,
  COUNTY,
  CITY,
  MAKE,
  MODEL,
  MODEL_YEAR,
  EV_TYPE,
  BASE_MSRP,
  SOURCE_FILE,
  SOURCE_CONTENT_KEY,
  INGESTED_AT AS OBSERVED_AT,
  VALID_FROM,
  VALID_TO,
  IS_CURRENT
FROM EV_CARS.GOLD.ICEBERG_EV_POPULATION
WHERE DOL_VEHICLE_ID = 'REPLACE_WITH_DOL_VEHICLE_ID'
ORDER BY VALID_FROM;

-- Review Iceberg table metadata and catalog details.
SHOW ICEBERG TABLES LIKE 'ICEBERG_EV_POPULATION' IN SCHEMA EV_CARS.GOLD;
