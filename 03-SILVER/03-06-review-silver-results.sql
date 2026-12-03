/* ============================================================================
   File: 03-06-review-silver-results.sql

   Purpose:
   Review Silver refresh state, data outcomes, duplicate evidence, quarantine,
   and Bronze-to-Silver reconciliation.

   Scope:
   Read-only review queries; this file creates no Snowflake objects.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-03
   Created by: Marco Norbiato

   Prerequisites:
   Silver DDL scripts 03-00 through 03-04 and the manual refresh in 03-05
   have completed successfully.

   Execution order: 03-06 (after manual refresh)
   ============================================================================ */

-- Confirm that all three dynamic tables are configured for manual refresh.
SHOW DYNAMIC TABLES IN SCHEMA EV_CARS.CURATED;
SHOW DYNAMIC TABLES IN SCHEMA EV_CARS.QUARANTINE;

-- Review current valid records and their source lineage.
SELECT
  COUNT(*) AS SILVER_CURRENT_RECORDS,
  COUNT(DISTINCT DOL_VEHICLE_ID) AS DISTINCT_VEHICLE_KEYS,
  MIN(INGESTED_AT) AS FIRST_SOURCE_INGESTION,
  MAX(INGESTED_AT) AS LAST_SOURCE_INGESTION
FROM EV_CARS.CURATED.DT_EV_POPULATION_CURRENT;

-- Review quarantine volume by explicit reason code.
SELECT
  INVALID_REASON_CODES,
  COUNT(*) AS OCCURRENCE_COUNT
FROM EV_CARS.QUARANTINE.DT_EV_POPULATION_INVALID
GROUP BY INVALID_REASON_CODES
ORDER BY OCCURRENCE_COUNT DESC, INVALID_REASON_CODES;

-- Review observed duplicate winner/loser occurrences.
SELECT *
FROM EV_CARS.CURATED.V_EV_POPULATION_DUPLICATE_SELECTION
ORDER BY DOL_VEHICLE_ID, WINNER_RANK;

-- Review the account for all source occurrences.
SELECT *
FROM EV_CARS.CURATED.V_EV_POPULATION_RECONCILIATION;

-- Review the latest dynamic-table refresh outcomes.
SELECT
  NAME,
  STATE,
  STATE_MESSAGE,
  REFRESH_TRIGGER,
  REFRESH_ACTION,
  DATA_TIMESTAMP
FROM TABLE(EV_CARS.INFORMATION_SCHEMA.DYNAMIC_TABLE_REFRESH_HISTORY())
WHERE NAME IN (
  'DT_EV_POPULATION_PARSED',
  'DT_EV_POPULATION_CURRENT',
  'DT_EV_POPULATION_INVALID'
)
ORDER BY DATA_TIMESTAMP DESC
LIMIT 20;
