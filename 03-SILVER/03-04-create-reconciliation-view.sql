/* ============================================================================
   File: 03-04-create-reconciliation-view.sql

   Purpose:
   Reconcile Bronze source-record occurrences with Silver and quarantine.

   Scope:
   Account separately for current valid winners, valid duplicates superseded
   during deduplication, and invalid or schema-incompatible quarantined rows.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-03
   Created by: Marco Norbiato

   Prerequisites:
   - 03-01-create-current-dynamic-table.sql
   - 03-02-create-quarantine-dynamic-table.sql

   Execution order: 03-04
   ============================================================================ */

CREATE OR REPLACE VIEW EV_CARS.CURATED.V_EV_POPULATION_RECONCILIATION
COMMENT = 'Record-level reconciliation from Bronze through Silver and quarantine'
AS
WITH COUNTS AS (
  SELECT
    (SELECT COUNT(*)
       FROM EV_CARS.CURATED.DT_EV_POPULATION_PARSED) AS BRONZE_SOURCE_OCCURRENCES,
    (SELECT COUNT(*)
       FROM EV_CARS.CURATED.DT_EV_POPULATION_CURRENT) AS SILVER_WINNERS,
    (SELECT COALESCE(COUNT_IF(IS_VALID), 0)
       FROM EV_CARS.CURATED.DT_EV_POPULATION_PARSED) AS VALID_SOURCE_OCCURRENCES,
    (SELECT COUNT(*)
       FROM EV_CARS.QUARANTINE.DT_EV_POPULATION_INVALID) AS QUARANTINED_OCCURRENCES
)
SELECT
  BRONZE_SOURCE_OCCURRENCES,
  SILVER_WINNERS,
  VALID_SOURCE_OCCURRENCES - SILVER_WINNERS AS VALID_DUPLICATES_SUPERSEDED,
  QUARANTINED_OCCURRENCES,
  SILVER_WINNERS
    + (VALID_SOURCE_OCCURRENCES - SILVER_WINNERS)
    + QUARANTINED_OCCURRENCES AS ACCOUNTED_FOR_OCCURRENCES,
  IFF(
    BRONZE_SOURCE_OCCURRENCES =
      SILVER_WINNERS
      + (VALID_SOURCE_OCCURRENCES - SILVER_WINNERS)
      + QUARANTINED_OCCURRENCES,
    'MATCH',
    'NOT MATCH'
  ) AS RECONCILIATION_STATUS
FROM COUNTS;
