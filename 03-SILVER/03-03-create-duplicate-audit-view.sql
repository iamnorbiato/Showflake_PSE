/* ============================================================================
   File: 03-03-create-duplicate-audit-view.sql

   Purpose:
   Expose real duplicate-key occurrences and make the selected winner visible.

   Scope:
   Return all valid occurrences for duplicated DOL Vehicle IDs, including the
   deterministic rank and source provenance. An empty result means no duplicate
   key was observed in the current Bronze data; it does not mean the rule is
   absent.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-03
   Created by: Marco Norbiato

   Prerequisite: 03-00-create-parsed-dynamic-table.sql
   Execution order: 03-03
   ============================================================================ */

CREATE OR REPLACE VIEW EV_CARS.CURATED.V_EV_POPULATION_DUPLICATE_SELECTION
COMMENT = 'Auditable duplicate occurrences and deterministic Silver winner selection'
AS
WITH RANKED_VALID_OCCURRENCES AS (
  SELECT
    DOL_VEHICLE_ID,
    SOURCE_FILE,
    SOURCE_CONTENT_KEY,
    SOURCE_FILE_LAST_MODIFIED,
    INGESTED_AT,
    SOURCE_ROW_INDEX,
    COUNT(*) OVER (
      PARTITION BY DOL_VEHICLE_ID
    ) AS KEY_OCCURRENCE_COUNT,
    ROW_NUMBER() OVER (
      PARTITION BY DOL_VEHICLE_ID
      ORDER BY
        INGESTED_AT DESC,
        SOURCE_FILE ASC,
        SOURCE_CONTENT_KEY ASC,
        SOURCE_ROW_INDEX DESC
    ) AS WINNER_RANK
  FROM EV_CARS.CURATED.DT_EV_POPULATION_PARSED
  WHERE IS_VALID
)
SELECT
  DOL_VEHICLE_ID,
  KEY_OCCURRENCE_COUNT,
  WINNER_RANK,
  IFF(WINNER_RANK = 1, 'SELECTED_WINNER', 'SUPERSEDED_VALID_DUPLICATE') AS SELECTION_STATUS,
  SOURCE_FILE,
  SOURCE_CONTENT_KEY,
  SOURCE_FILE_LAST_MODIFIED,
  INGESTED_AT,
  SOURCE_ROW_INDEX
FROM RANKED_VALID_OCCURRENCES
WHERE KEY_OCCURRENCE_COUNT > 1;
