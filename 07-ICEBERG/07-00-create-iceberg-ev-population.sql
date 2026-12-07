/* ============================================================================
   File: 07-00-create-iceberg-ev-population.sql

   Purpose:
   Create an empty Snowflake-managed Iceberg table with explicit vehicle-state
   history (SCD Type 2).

   Scope:
   Store one row per observed version of a DOL_VEHICLE_ID. VALID_FROM is
   inclusive and VALID_TO is exclusive. Both use source INGESTED_AT as
   observation time, not as a business-effective date. The table retains
   selected Gold fields and source lineage for cross-engine-friendly analysis.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-04
   Created by: Marco Norbiato

   Prerequisites:
   - EV_CARS.GOLD.DT_FACT_EV_POPULATION and its dimensions exist.
   - A running current warehouse is selected.
   - The execution role can create and write Iceberg tables in EV_CARS.GOLD.

   Execution order: 07-00 (before 07-01 and 07-02)
   ============================================================================ */

CREATE ICEBERG TABLE IF NOT EXISTS EV_CARS.GOLD.ICEBERG_EV_POPULATION (
  DOL_VEHICLE_ID VARCHAR,
  GEO_KEY VARCHAR,
  VEHICLE_PROFILE_KEY VARCHAR,
  STATE_HASH VARCHAR,
  STATE VARCHAR,
  COUNTY VARCHAR,
  CITY VARCHAR,
  ZIP_CODE VARCHAR,
  MODEL_YEAR NUMBER(38, 0),
  MAKE VARCHAR,
  MODEL VARCHAR,
  EV_TYPE VARCHAR,
  CAFV_TYPE VARCHAR,
  ELECTRIC_RANGE NUMBER(38, 0),
  BASE_MSRP NUMBER(38, 0),
  VEHICLE_COUNT NUMBER(1, 0),
  SOURCE_FILE VARCHAR,
  SOURCE_CONTENT_KEY VARCHAR,
  SOURCE_FILE_LAST_MODIFIED TIMESTAMP_LTZ(6),
  INGESTED_AT TIMESTAMP_LTZ(6),
  SOURCE_ROW_INDEX NUMBER(38, 0),
  SOURCE_SID VARCHAR,
  SOURCE_RECORD_ID VARCHAR,
  SOURCE_UPDATED_AT_EPOCH NUMBER(38, 0),
  VALID_FROM TIMESTAMP_LTZ(6),
  VALID_TO TIMESTAMP_LTZ(6),
  IS_CURRENT BOOLEAN
)
CATALOG = 'SNOWFLAKE'
EXTERNAL_VOLUME = 'SNOWFLAKE_MANAGED'
COMMENT = 'Iceberg vehicle-state history; validity timestamps represent source observation time';
