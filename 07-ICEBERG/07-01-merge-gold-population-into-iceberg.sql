/* ============================================================================
   File: 07-01-merge-gold-population-into-iceberg.sql

   Purpose:
   Apply the latest Gold state to the Iceberg history table without overwriting
   prior vehicle versions.

   Scope:
   New vehicle IDs create their first current version. Changed business
   attributes close the prior version at the new source INGESTED_AT and add a
   current version. Unchanged states and repeated executions add no history
   row. INGESTED_AT is observation time, not a business-effective timestamp.
   A single MERGE performs the close-and-insert actions atomically.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-04
   Created by: Marco Norbiato

   Prerequisites:
   - 07-00-create-iceberg-ev-population.sql has completed.
   - Gold Dynamic Tables have been refreshed after the intended source load.

   Execution order: 07-01 (after 07-00; before 07-02)
   ============================================================================ */

MERGE INTO EV_CARS.GOLD.ICEBERG_EV_POPULATION AS TARGET
USING (
  WITH GOLD_SOURCE AS (
    SELECT
      F.DOL_VEHICLE_ID,
      F.GEO_KEY,
      F.VEHICLE_PROFILE_KEY,
      SHA2(TO_JSON(ARRAY_CONSTRUCT(
        F.GEO_KEY,
        F.VEHICLE_PROFILE_KEY,
        G.STATE,
        G.COUNTY,
        G.CITY,
        G.ZIP_CODE,
        V.MODEL_YEAR,
        V.MAKE,
        V.MODEL,
        V.EV_TYPE,
        V.CAFV_TYPE,
        F.ELECTRIC_RANGE,
        F.BASE_MSRP,
        F.VEHICLE_COUNT
      )), 256) AS STATE_HASH,
      G.STATE,
      G.COUNTY,
      G.CITY,
      G.ZIP_CODE,
      V.MODEL_YEAR,
      V.MAKE,
      V.MODEL,
      V.EV_TYPE,
      V.CAFV_TYPE,
      F.ELECTRIC_RANGE,
      F.BASE_MSRP,
      F.VEHICLE_COUNT,
      F.SOURCE_FILE,
      F.SOURCE_CONTENT_KEY,
      F.SOURCE_FILE_LAST_MODIFIED::TIMESTAMP_LTZ(6) AS SOURCE_FILE_LAST_MODIFIED,
      F.INGESTED_AT::TIMESTAMP_LTZ(6) AS INGESTED_AT,
      F.SOURCE_ROW_INDEX,
      F.SOURCE_SID,
      F.SOURCE_RECORD_ID,
      F.SOURCE_UPDATED_AT_EPOCH,
      F.INGESTED_AT::TIMESTAMP_LTZ(6) AS OBSERVED_AT
    FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
    JOIN EV_CARS.GOLD.DT_DIM_GEOGRAPHY G
      ON F.GEO_KEY = G.GEO_KEY
    JOIN EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE V
      ON F.VEHICLE_PROFILE_KEY = V.VEHICLE_PROFILE_KEY
  ),
  COMPARED AS (
    SELECT
      S.*,
      C.DOL_VEHICLE_ID AS CURRENT_VEHICLE_ID,
      C.STATE_HASH AS CURRENT_STATE_HASH
    FROM GOLD_SOURCE S
    LEFT JOIN EV_CARS.GOLD.ICEBERG_EV_POPULATION C
      ON S.DOL_VEHICLE_ID = C.DOL_VEHICLE_ID
     AND C.IS_CURRENT = TRUE
  ),
  MERGE_SOURCE AS (
    -- Match and close the prior version when a vehicle's business state changed.
    SELECT
      DOL_VEHICLE_ID AS MERGE_VEHICLE_ID,
      'CLOSE' AS MERGE_ACTION,
      COMPARED.*
    FROM COMPARED
    WHERE CURRENT_VEHICLE_ID IS NOT NULL
      AND CURRENT_STATE_HASH <> STATE_HASH

    UNION ALL

    -- A NULL match key inserts the changed or newly observed current version.
    SELECT
      NULL AS MERGE_VEHICLE_ID,
      'INSERT' AS MERGE_ACTION,
      COMPARED.*
    FROM COMPARED
    WHERE CURRENT_VEHICLE_ID IS NULL
       OR CURRENT_STATE_HASH <> STATE_HASH
  )
  SELECT * FROM MERGE_SOURCE
) AS SOURCE
  ON TARGET.DOL_VEHICLE_ID = SOURCE.MERGE_VEHICLE_ID
 AND TARGET.IS_CURRENT = TRUE
WHEN MATCHED AND SOURCE.MERGE_ACTION = 'CLOSE' THEN UPDATE SET
  TARGET.VALID_TO = SOURCE.OBSERVED_AT,
  TARGET.IS_CURRENT = FALSE
WHEN NOT MATCHED AND SOURCE.MERGE_ACTION = 'INSERT' THEN INSERT (
  DOL_VEHICLE_ID,
  GEO_KEY,
  VEHICLE_PROFILE_KEY,
  STATE_HASH,
  STATE,
  COUNTY,
  CITY,
  ZIP_CODE,
  MODEL_YEAR,
  MAKE,
  MODEL,
  EV_TYPE,
  CAFV_TYPE,
  ELECTRIC_RANGE,
  BASE_MSRP,
  VEHICLE_COUNT,
  SOURCE_FILE,
  SOURCE_CONTENT_KEY,
  SOURCE_FILE_LAST_MODIFIED,
  INGESTED_AT,
  SOURCE_ROW_INDEX,
  SOURCE_SID,
  SOURCE_RECORD_ID,
  SOURCE_UPDATED_AT_EPOCH,
  VALID_FROM,
  VALID_TO,
  IS_CURRENT
) VALUES (
  SOURCE.DOL_VEHICLE_ID,
  SOURCE.GEO_KEY,
  SOURCE.VEHICLE_PROFILE_KEY,
  SOURCE.STATE_HASH,
  SOURCE.STATE,
  SOURCE.COUNTY,
  SOURCE.CITY,
  SOURCE.ZIP_CODE,
  SOURCE.MODEL_YEAR,
  SOURCE.MAKE,
  SOURCE.MODEL,
  SOURCE.EV_TYPE,
  SOURCE.CAFV_TYPE,
  SOURCE.ELECTRIC_RANGE,
  SOURCE.BASE_MSRP,
  SOURCE.VEHICLE_COUNT,
  SOURCE.SOURCE_FILE,
  SOURCE.SOURCE_CONTENT_KEY,
  SOURCE.SOURCE_FILE_LAST_MODIFIED,
  SOURCE.INGESTED_AT,
  SOURCE.SOURCE_ROW_INDEX,
  SOURCE.SOURCE_SID,
  SOURCE.SOURCE_RECORD_ID,
  SOURCE.SOURCE_UPDATED_AT_EPOCH,
  SOURCE.OBSERVED_AT,
  NULL,
  TRUE
);
