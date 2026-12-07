/* ============================================================================
   File: 09-02-validate-semantic-queries.sql

   Purpose:
   Run deterministic SQL equivalents for the representative semantic questions.

   Scope:
   Validate observed counts, positive-only range/MSRP treatment, and
   geography/profile relationships without invoking Cortex Analyst.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-07
   Created by: Marco Norbiato

   Prerequisites:
   - Gold fact and dimensions exist and have been refreshed.
   - 09-00-create-ev-population-semantic-view.sql has completed.

   Execution order: 09-02 after 09-00 and 09-01
   ============================================================================ */

-- Total observed vehicles; expected to reconcile to the current Gold fact count.
SELECT SUM(F.VEHICLE_COUNT) AS OBSERVED_VEHICLES
FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F;

-- Observed counts by source EV type (for example, BEV and PHEV).
SELECT
  P.EV_TYPE,
  SUM(F.VEHICLE_COUNT) AS OBSERVED_VEHICLES
FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
JOIN EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE P
  ON F.VEHICLE_PROFILE_KEY = P.VEHICLE_PROFILE_KEY
GROUP BY P.EV_TYPE
ORDER BY OBSERVED_VEHICLES DESC;

-- Geographic distribution by state.
SELECT
  G.STATE,
  SUM(F.VEHICLE_COUNT) AS OBSERVED_VEHICLES
FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
JOIN EV_CARS.GOLD.DT_DIM_GEOGRAPHY G
  ON F.GEO_KEY = G.GEO_KEY
GROUP BY G.STATE
ORDER BY OBSERVED_VEHICLES DESC NULLS LAST;

-- Average range excludes zero and other non-positive values; expose coverage too.
SELECT
  P.EV_TYPE,
  AVG(IFF(F.ELECTRIC_RANGE > 0, F.ELECTRIC_RANGE, NULL))
    AS AVG_POSITIVE_ELECTRIC_RANGE,
  SUM(IFF(F.ELECTRIC_RANGE > 0, F.VEHICLE_COUNT, 0))
    AS VEHICLES_WITH_POSITIVE_RANGE,
  SUM(F.VEHICLE_COUNT) AS TOTAL_OBSERVED_VEHICLES
FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
JOIN EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE P
  ON F.VEHICLE_PROFILE_KEY = P.VEHICLE_PROFILE_KEY
GROUP BY P.EV_TYPE
ORDER BY P.EV_TYPE;

-- MSRP zero is excluded from the mean; this is not a current market-price metric.
SELECT
  P.MAKE,
  P.MODEL_YEAR,
  AVG(IFF(F.BASE_MSRP > 0, F.BASE_MSRP, NULL))
    AS AVG_POSITIVE_BASE_MSRP,
  SUM(IFF(F.BASE_MSRP > 0, F.VEHICLE_COUNT, 0))
    AS VEHICLES_WITH_POSITIVE_MSRP,
  SUM(F.VEHICLE_COUNT) AS TOTAL_OBSERVED_VEHICLES
FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
JOIN EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE P
  ON F.VEHICLE_PROFILE_KEY = P.VEHICLE_PROFILE_KEY
GROUP BY P.MAKE, P.MODEL_YEAR
ORDER BY P.MAKE, P.MODEL_YEAR;

-- CAFV classification counts by state.
SELECT
  G.STATE,
  P.CAFV_TYPE,
  SUM(F.VEHICLE_COUNT) AS OBSERVED_VEHICLES
FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
JOIN EV_CARS.GOLD.DT_DIM_GEOGRAPHY G
  ON F.GEO_KEY = G.GEO_KEY
JOIN EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE P
  ON F.VEHICLE_PROFILE_KEY = P.VEHICLE_PROFILE_KEY
GROUP BY G.STATE, P.CAFV_TYPE
ORDER BY G.STATE, OBSERVED_VEHICLES DESC;
