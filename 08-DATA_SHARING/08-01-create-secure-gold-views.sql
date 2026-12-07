/* ============================================================================
   File: 08-01-create-secure-gold-views.sql

   Purpose:
   Publish selected Gold aggregates through secure consumer-facing views.

   Scope:
   Expose geography, EV type, make/model/year, and CAFV aggregates. Do not
   expose Bronze, Silver, raw source payloads, or row-level vehicle records.

   Dataset: ElectricVehiclePopulationData.json
   Created at: 2026-12-07
   Created by: Marco Norbiato

   Prerequisites:
   - 08-00-create-sharing-schema.sql has completed.
   - The four Gold aggregate views from 06-04 exist and are readable.

   Execution order: 08-01 (after 08-00; before 08-02)
   ============================================================================ */

CREATE OR REPLACE SECURE VIEW EV_CARS.SHARING.V_EV_POPULATION_BY_GEOGRAPHY
COMMENT = 'Shared observed EV counts and dataset shares by state, county, and city'
AS
SELECT *
FROM EV_CARS.GOLD.V_EV_POPULATION_BY_GEOGRAPHY;

CREATE OR REPLACE SECURE VIEW EV_CARS.SHARING.V_EV_TYPE_MIX_BY_GEOGRAPHY
COMMENT = 'Shared observed BEV and PHEV counts and geography shares'
AS
SELECT *
FROM EV_CARS.GOLD.V_EV_TYPE_MIX_BY_GEOGRAPHY;

CREATE OR REPLACE SECURE VIEW EV_CARS.SHARING.V_EV_MAKE_MODEL_YEAR
COMMENT = 'Shared observed vehicle counts and positive MSRP metrics by make and model year'
AS
SELECT *
FROM EV_CARS.GOLD.V_EV_MAKE_MODEL_YEAR;

CREATE OR REPLACE SECURE VIEW EV_CARS.SHARING.V_CAFV_CLASSIFICATION_BY_GEOGRAPHY
COMMENT = 'Shared observed counts by CAFV classification and state'
AS
SELECT *
FROM EV_CARS.GOLD.V_CAFV_CLASSIFICATION_BY_GEOGRAPHY;
