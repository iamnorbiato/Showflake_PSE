/* ============================================================================
   File: 06-04-create-gold-aggregate-views.sql

   Purpose:
   Expose business-ready SQL aggregates for geography, vehicle type, make/model year, and CAFV classification.

   Scope:
   Percentages describe shares within this observed snapshot only. They are not fleet adoption or market-share rates because no total-vehicle denominator is present. No time trend is inferred from model year or source update metadata.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-04
   Created by: Marco Norbiato

   Prerequisites:
   - Silver Dynamic Tables have been created.
   - WH_HIRE_ME_SNOW exists and is usable by the execution role.

   Execution order: 06-04 after Gold tables
   ============================================================================ */

CREATE OR REPLACE VIEW EV_CARS.GOLD.V_EV_POPULATION_BY_GEOGRAPHY
COMMENT = 'Observed EV population counts and shares by state, county, and city'
AS
SELECT
  G.STATE, G.COUNTY, G.CITY,
  COUNT(*) AS VEHICLE_COUNT,
  ROUND(100.0 * COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (), 0), 2) AS DATASET_SHARE_PERCENT
FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
JOIN EV_CARS.GOLD.DT_DIM_GEOGRAPHY G ON F.GEO_KEY = G.GEO_KEY
GROUP BY G.STATE, G.COUNTY, G.CITY;

CREATE OR REPLACE VIEW EV_CARS.GOLD.V_EV_TYPE_MIX_BY_GEOGRAPHY
COMMENT = 'Observed BEV and PHEV counts and within-geography shares'
AS
SELECT
  G.STATE, G.COUNTY, G.CITY, V.EV_TYPE,
  COUNT(*) AS VEHICLE_COUNT,
  ROUND(100.0 * COUNT(*) / NULLIF(SUM(COUNT(*)) OVER
    (PARTITION BY G.STATE, G.COUNTY, G.CITY), 0), 2) AS GEOGRAPHY_SHARE_PERCENT
FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
JOIN EV_CARS.GOLD.DT_DIM_GEOGRAPHY G ON F.GEO_KEY = G.GEO_KEY
JOIN EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE V
  ON F.VEHICLE_PROFILE_KEY = V.VEHICLE_PROFILE_KEY
GROUP BY G.STATE, G.COUNTY, G.CITY, V.EV_TYPE;

CREATE OR REPLACE VIEW EV_CARS.GOLD.V_EV_MAKE_MODEL_YEAR
COMMENT = 'Observed vehicle counts by make, model, model year, and EV type'
AS
SELECT
  V.MAKE, V.MODEL, V.MODEL_YEAR, V.EV_TYPE,
  COUNT(*) AS VEHICLE_COUNT,
  ROUND(AVG(V.ELECTRIC_RANGE), 1) AS AVG_ELECTRIC_RANGE,
  COUNT_IF(V.BASE_MSRP > 0) AS POSITIVE_MSRP_VEHICLE_COUNT,
  ROUND(AVG(IFF(V.BASE_MSRP > 0, V.BASE_MSRP, NULL)), 2) AS AVG_POSITIVE_BASE_MSRP
FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
JOIN EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE V
  ON F.VEHICLE_PROFILE_KEY = V.VEHICLE_PROFILE_KEY
GROUP BY V.MAKE, V.MODEL, V.MODEL_YEAR, V.EV_TYPE;

CREATE OR REPLACE VIEW EV_CARS.GOLD.V_CAFV_CLASSIFICATION_BY_GEOGRAPHY
COMMENT = 'Observed counts by CAFV eligibility classification and state'
AS
SELECT
  G.STATE, V.CAFV_TYPE,
  COUNT(*) AS VEHICLE_COUNT,
  ROUND(100.0 * COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (PARTITION BY G.STATE), 0), 2)
    AS STATE_SHARE_PERCENT
FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
JOIN EV_CARS.GOLD.DT_DIM_GEOGRAPHY G ON F.GEO_KEY = G.GEO_KEY
JOIN EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE V
  ON F.VEHICLE_PROFILE_KEY = V.VEHICLE_PROFILE_KEY
GROUP BY G.STATE, V.CAFV_TYPE;
