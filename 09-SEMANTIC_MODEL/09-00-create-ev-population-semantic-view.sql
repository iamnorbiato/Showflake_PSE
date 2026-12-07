/* ============================================================================
   File: 09-00-create-ev-population-semantic-view.sql

   Purpose:
   Define a governed business vocabulary over the Gold EV Population model for
   future natural-language analytics.

   Scope:
   Model one observed vehicle per fact row, with Gold geography and vehicle
   profile dimensions. Define business dimensions, metrics, Cortex Analyst
   guidance, and representative verified-query examples.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-07
   Created by: Marco Norbiato

   Prerequisites:
   - Gold fact and dimensions exist and have been refreshed.
   - The role can create semantic views in EV_CARS.GOLD and select from the
     three Gold Dynamic Tables used below.

   Execution order: 09-00 before 09-01 through 09-02
   ============================================================================ */

CREATE OR REPLACE SEMANTIC VIEW EV_CARS.GOLD.SV_EV_POPULATION_INTELLIGENCE
  TABLES (
    FACT AS EV_CARS.GOLD.DT_FACT_EV_POPULATION
      PRIMARY KEY (DOL_VEHICLE_ID)
      WITH SYNONYMS ('vehicle population', 'observed vehicles')
      COMMENT = 'One row per current valid DOL Vehicle ID in the observed dataset',
    GEO AS EV_CARS.GOLD.DT_DIM_GEOGRAPHY
      PRIMARY KEY (GEO_KEY)
      COMMENT = 'Observed administrative and geographic descriptors',
    PROFILE AS EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE
      PRIMARY KEY (VEHICLE_PROFILE_KEY)
      COMMENT = 'Observed vehicle characteristics and source-reported MSRP'
  )
  RELATIONSHIPS (
    FACT_TO_GEO AS FACT (GEO_KEY) REFERENCES GEO (GEO_KEY),
    FACT_TO_PROFILE AS FACT (VEHICLE_PROFILE_KEY)
      REFERENCES PROFILE (VEHICLE_PROFILE_KEY)
  )
  FACTS (
    FACT.VEHICLE_COUNT AS VEHICLE_COUNT
      COMMENT = 'One observed vehicle per fact row; aggregate with SUM',
    FACT.ELECTRIC_RANGE AS ELECTRIC_RANGE
      COMMENT = 'Source-reported electric range; zero values are excluded from positive-range averages',
    FACT.BASE_MSRP AS BASE_MSRP
      COMMENT = 'Source-reported base MSRP; zero values are excluded from positive-MSRP metrics'
  )
  DIMENSIONS (
    GEO.STATE AS STATE
      WITH SYNONYMS ('state', 'states', 'estado', 'estados')
      COMMENT = 'State reported for the observed vehicle',
    GEO.COUNTY AS COUNTY
      WITH SYNONYMS ('county', 'counties', 'condado')
      COMMENT = 'County reported for the observed vehicle',
    GEO.CITY AS CITY
      WITH SYNONYMS ('city', 'cities', 'cidade', 'cidades')
      COMMENT = 'City reported for the observed vehicle',
    GEO.ZIP_CODE AS ZIP_CODE
      WITH SYNONYMS ('ZIP code', 'postal code', 'CEP')
      COMMENT = 'Reported postal code',
    PROFILE.MAKE AS MAKE
      WITH SYNONYMS ('make', 'manufacturer', 'brand', 'fabricante', 'marca')
      COMMENT = 'Vehicle manufacturer as reported by the source',
    PROFILE.MODEL AS MODEL
      WITH SYNONYMS ('model', 'vehicle model', 'modelo')
      COMMENT = 'Vehicle model as reported by the source',
    PROFILE.MODEL_YEAR AS MODEL_YEAR
      WITH SYNONYMS ('model year', 'year model', 'ano do modelo')
      COMMENT = 'Vehicle model year; this is not an observation date',
    PROFILE.EV_TYPE AS EV_TYPE
      WITH SYNONYMS ('EV type', 'electric vehicle type', 'tipo de veículo elétrico')
      COMMENT = 'Source classification such as BEV or PHEV',
    PROFILE.CAFV_TYPE AS CAFV_TYPE
      WITH SYNONYMS ('CAFV classification', 'clean fuel vehicle eligibility')
      COMMENT = 'Source-reported Clean Alternative Fuel Vehicle eligibility classification'
  )
  METRICS (
    FACT.OBSERVED_VEHICLES AS SUM(FACT.VEHICLE_COUNT)
      WITH SYNONYMS ('vehicle count', 'number of vehicles', 'quantidade de veículos')
      COMMENT = 'Count of valid vehicles represented in this dataset snapshot',
    FACT.VEHICLES_WITH_POSITIVE_RANGE AS
      SUM(IFF(FACT.ELECTRIC_RANGE > 0, FACT.VEHICLE_COUNT, 0))
      COMMENT = 'Observed vehicles with a positive source-reported electric range',
    FACT.AVG_POSITIVE_ELECTRIC_RANGE AS
      AVG(IFF(FACT.ELECTRIC_RANGE > 0, FACT.ELECTRIC_RANGE, NULL))
      WITH SYNONYMS ('average electric range', 'alcance elétrico médio')
      COMMENT = 'Average of positive source-reported electric range values only',
    FACT.VEHICLES_WITH_POSITIVE_MSRP AS
      SUM(IFF(FACT.BASE_MSRP > 0, FACT.VEHICLE_COUNT, 0))
      COMMENT = 'Observed vehicles whose source-reported base MSRP is positive',
    FACT.AVG_POSITIVE_BASE_MSRP AS
      AVG(IFF(FACT.BASE_MSRP > 0, FACT.BASE_MSRP, NULL))
      WITH SYNONYMS ('average positive MSRP', 'average reported base MSRP')
      COMMENT = 'Average source-reported base MSRP among positive values only; not a current market price'
  )
  COMMENT = 'Governed semantic model for observed EV Population Gold data'
  AI_SQL_GENERATION 'Use only the defined Gold facts, dimensions, and metrics. Treat results as counts and attributes in the observed dataset, not total fleet adoption or market share. Do not infer a time trend from MODEL_YEAR or source update metadata. For electric range and base MSRP averages, use the positive-value metrics and report their positive-value counts when useful. Describe BASE_MSRP as source-reported, not current market price. State the filters and grouping used.'
  AI_QUESTION_CATEGORIZATION 'Answer questions about the observed EV Population dataset using its defined metrics and dimensions. If asked for adoption, market share, total registered vehicles, or a time trend that the dataset cannot support, explain that the required denominator or historical observation series is not available. Ask for clarification when geography, vehicle group, or requested period is ambiguous.'
  AI_VERIFIED_QUERIES (
    observed_vehicle_total AS (
      QUESTION 'How many valid vehicles are represented in the current dataset?'
      ONBOARDING_QUESTION TRUE
      SQL 'SELECT SUM(F.VEHICLE_COUNT) AS OBSERVED_VEHICLES
           FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F'
    ),
    observed_vehicle_count_by_type AS (
      QUESTION 'How many observed vehicles are BEV and how many are PHEV?'
      ONBOARDING_QUESTION TRUE
      SQL 'SELECT P.EV_TYPE, SUM(F.VEHICLE_COUNT) AS OBSERVED_VEHICLES
           FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
           JOIN EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE P
             ON F.VEHICLE_PROFILE_KEY = P.VEHICLE_PROFILE_KEY
           GROUP BY P.EV_TYPE
           ORDER BY OBSERVED_VEHICLES DESC'
    ),
    observed_vehicle_count_by_state AS (
      QUESTION 'Which states have the most observed vehicles?'
      ONBOARDING_QUESTION FALSE
      SQL 'SELECT G.STATE, SUM(F.VEHICLE_COUNT) AS OBSERVED_VEHICLES
           FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
           JOIN EV_CARS.GOLD.DT_DIM_GEOGRAPHY G
             ON F.GEO_KEY = G.GEO_KEY
           GROUP BY G.STATE
           ORDER BY OBSERVED_VEHICLES DESC NULLS LAST'
    ),
    positive_range_by_type AS (
      QUESTION 'What is the average positive electric range by EV type?'
      ONBOARDING_QUESTION FALSE
      SQL 'SELECT P.EV_TYPE,
                  AVG(IFF(F.ELECTRIC_RANGE > 0, F.ELECTRIC_RANGE, NULL))
                    AS AVG_POSITIVE_ELECTRIC_RANGE,
                  SUM(IFF(F.ELECTRIC_RANGE > 0, F.VEHICLE_COUNT, 0))
                    AS VEHICLES_WITH_POSITIVE_RANGE
           FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
           JOIN EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE P
             ON F.VEHICLE_PROFILE_KEY = P.VEHICLE_PROFILE_KEY
           GROUP BY P.EV_TYPE
           ORDER BY P.EV_TYPE'
    ),
    positive_msrp_by_make_model_year AS (
      QUESTION 'What is the average positive source-reported base MSRP by make and model year?'
      ONBOARDING_QUESTION FALSE
      SQL 'SELECT P.MAKE, P.MODEL_YEAR,
                  AVG(IFF(F.BASE_MSRP > 0, F.BASE_MSRP, NULL))
                    AS AVG_POSITIVE_BASE_MSRP,
                  SUM(IFF(F.BASE_MSRP > 0, F.VEHICLE_COUNT, 0))
                    AS VEHICLES_WITH_POSITIVE_MSRP
           FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
           JOIN EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE P
             ON F.VEHICLE_PROFILE_KEY = P.VEHICLE_PROFILE_KEY
           GROUP BY P.MAKE, P.MODEL_YEAR
           ORDER BY P.MAKE, P.MODEL_YEAR'
    ),
    cafv_counts_by_state AS (
      QUESTION 'How are observed vehicles distributed by CAFV classification in each state?'
      ONBOARDING_QUESTION FALSE
      SQL 'SELECT G.STATE, P.CAFV_TYPE,
                  SUM(F.VEHICLE_COUNT) AS OBSERVED_VEHICLES
           FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
           JOIN EV_CARS.GOLD.DT_DIM_GEOGRAPHY G
             ON F.GEO_KEY = G.GEO_KEY
           JOIN EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE P
             ON F.VEHICLE_PROFILE_KEY = P.VEHICLE_PROFILE_KEY
           GROUP BY G.STATE, P.CAFV_TYPE
           ORDER BY G.STATE, OBSERVED_VEHICLES DESC'
    )
  );
