# EV Population Data Dictionary

## Purpose and scope

This document is the consolidated data dictionary for the EV Population pipeline. It describes the source JSON contract, the typed Silver representation, the Gold model, the Iceberg history table, and the operational metadata used to trace and validate pipeline runs.

The source schema is taken from `ElectricVehiclePopulationData.json` (`meta.view.columns`). Snowflake target types and transformation rules are taken from the project SQL definitions. Source types and Snowflake types are shown separately because several source fields arrive as text and are converted in Silver.

## 1. Source JSON contract

The document root contains `meta` and `data`. `meta.view.columns` describes the ordered 28-field array contract; each element of `data` is one source occurrence with values in that order. Source array positions below are one-based for readability. SQL array indexes are zero-based.

### 1.1 Socrata metadata fields — positions 1–8

The source metadata fields have Socrata `dataTypeName = meta_data`. They are retained in the original `SOURCE_RECORD` payload. Silver extracts the fields explicitly listed in the mapping column.

| Position | Source field | Meaning | Silver mapping |
|---:|---|---|---|
| 1 | `:sid` | Socrata row identifier. | `SOURCE_SID` |
| 2 | `:id` | Socrata row record identifier. | `SOURCE_RECORD_ID` |
| 3 | `:position` | Source row position metadata. | Preserved in `SOURCE_RECORD`; not separately projected. |
| 4 | `:created_at` | Source creation timestamp metadata, represented by the source as an epoch value. | Preserved in `SOURCE_RECORD`; not separately projected. |
| 5 | `:created_meta` | Opaque Socrata creation metadata. | Preserved in `SOURCE_RECORD`; not separately projected. |
| 6 | `:updated_at` | Source update timestamp metadata, represented by the source as an epoch value. | `SOURCE_UPDATED_AT_EPOCH` |
| 7 | `:updated_meta` | Opaque Socrata update metadata. | Preserved in `SOURCE_RECORD`; not separately projected. |
| 8 | `:meta` | Opaque Socrata row metadata payload. | Preserved in `SOURCE_RECORD`; not separately projected. |

`SOURCE_ROW_INDEX` is generated from the array occurrence index during flattening. It is not the same field as Socrata `:position`.

The JSON declares all eight system fields as `meta_data` and does not provide field-level descriptions for them. Their descriptions above are operational interpretations based on the field names and observed payload; the original values remain available in `SOURCE_RECORD`.

### 1.2 Vehicle data fields — positions 9–28

| Position | Source field | Socrata source type | Meaning | Silver field / Snowflake type | Null policy and transformation |
|---:|---|---|---|---|---|
| 9 | `vin_1_10` | `text` | First 10 characters of the vehicle VIN. | `VIN_1_10` / `VARCHAR` | Optional; trimmed. Not treated as a unique key. |
| 10 | `county` | `text` | County where the registered owner resides. | `COUNTY` / `VARCHAR` | Optional; trimmed. |
| 11 | `city` | `text` | City where the registered owner resides. | `CITY` / `VARCHAR` | Optional; trimmed. |
| 12 | `state` | `text` | State where the registered owner resides. | `STATE` / `VARCHAR` | Optional; trimmed and uppercased. |
| 13 | `zip_code` | `text` | Five-digit postal code of the registered vehicle. | `ZIP_CODE` / `VARCHAR` | Optional; retained as text to preserve leading zeroes. |
| 14 | `model_year` | `text` | Model year decoded from the VIN. | `MODEL_YEAR` / `NUMBER(38,0)` | Optional; converted to an integer. Invalid populated values are classified. |
| 15 | `make` | `text` | Vehicle manufacturer decoded from the VIN. | `MAKE` / `VARCHAR` | Optional; trimmed. |
| 16 | `model` | `text` | Vehicle model decoded from the VIN. | `MODEL` / `VARCHAR` | Optional; trimmed. |
| 17 | `ev_type` | `text` | Distinguishes battery electric and plug-in hybrid vehicles. | `EV_TYPE` / `VARCHAR` | Optional; trimmed. |
| 18 | `cafv_type` | `text` | Clean Alternative Fuel Vehicle eligibility classification. | `CAFV_TYPE` / `VARCHAR` | Optional; trimmed. |
| 19 | `electric_range` | `number` | Distance the vehicle can travel using electric charge. | `ELECTRIC_RANGE` / `NUMBER(38,0)` | Optional; populated values must parse to a non-negative integer to remain valid. Positive range is a review-level business check, not a row-rejection rule. |
| 20 | `base_msrp` | `number` | Lowest Manufacturer's Suggested Retail Price for a trim of the model. | `BASE_MSRP` / `NUMBER(38,0)` | Optional; populated values must parse to a non-negative integer to remain valid. Zero is retained as reported and is not treated as a positive price in the Gold average. |
| 21 | `legislative_district` | `number` | Washington State legislative district of the registered owner. | `LEGISLATIVE_DISTRICT` / `NUMBER(38,0)` | Optional; populated values must parse to a non-negative integer to remain valid. |
| 22 | `dol_vehicle_id` | `text` | Unique vehicle identifier assigned by the Department of Licensing. | `DOL_VEHICLE_ID` / `VARCHAR` | Required candidate business key; trimmed and required for a valid Silver row. |
| 23 | `geocoded_column` | `point` | Geocoded point at the center of the vehicle's ZIP code. | `GEOCODED_LOCATION` / `GEOGRAPHY` | Optional; parsed from the source point/WKT representation. An unparsable populated value is classified as invalid. |
| 24 | `electric_utility` | `text` | Electric utility service territory associated with the registered address. | `ELECTRIC_UTILITY` / `VARCHAR` | Optional; trimmed. Source may delimit overlapping utility values. |
| 25 | `_2020_census_tract` | `text` | 2020 Census Tract geographic identifier (GEOID). | `CENSUS_TRACT` / `VARCHAR` | Optional; trimmed and retained as text. |
| 26 | `:@computed_region_x4ys_rtnd` | `number` | Socrata computed county-region identifier. | `COMPUTED_COUNTY_REGION_ID` / `VARCHAR` | Optional; cast to text to preserve identifier semantics. |
| 27 | `:@computed_region_fny7_vc3j` | `number` | Socrata computed congressional-region identifier. | `COMPUTED_CONGRESSIONAL_REGION_ID` / `VARCHAR` | Optional; cast to text to preserve identifier semantics. |
| 28 | `:@computed_region_8ddd_yn5v` | `number` | Socrata computed legislative-region identifier. | `COMPUTED_LEGISLATIVE_REGION_ID` / `VARCHAR` | Optional; cast to text to preserve identifier semantics. |

The source contract validation checks both the field count (28) and the ordered `fieldName` values. A JSON document without this expected header is not accepted by the current Bronze contract, even if its `data` array might contain useful values.

## 2. Bronze document and ingestion metadata

Object: `EV_CARS.RAW.RAW_EV_POPULATION_DOCUMENT`. One row stores one complete source JSON document; `RAW_DOCUMENT` remains unmodified.

| Column | Snowflake type | Meaning |
|---|---|---|
| `SOURCE_FILE` | `VARCHAR` | Stage filename associated with the document. |
| `INGESTED_AT` | `TIMESTAMP_LTZ` | Timestamp when the document was loaded into Bronze. |
| `RAW_DOCUMENT` | `VARIANT` | Complete source JSON payload. |
| `SOURCE_CONTENT_KEY` | `VARCHAR` | Stage content key used to identify the file content and avoid re-ingesting an already processed file. |
| `SOURCE_FILE_LAST_MODIFIED` | `TIMESTAMP_NTZ` | File modification timestamp reported by the stage. |
| `SOURCE_RECORD_COUNT` | `NUMBER(38,0)` | Number of elements declared in the JSON `data` array. |
| `SOURCE_COLUMN_COUNT` | `NUMBER(38,0)` | Number of fields declared in `meta.view.columns`. |

The last four columns are added by the Bronze control/migration script after the initial raw table is created.

## 3. Silver record model

### 3.1 Parsed occurrences

Object: `EV_CARS.CURATED.DT_EV_POPULATION_PARSED`. One row represents one occurrence in a Bronze document's `data` array. It retains the source record and lineage, exposes typed fields from section 1.2, and classifies validity.

| Silver technical field | Snowflake type | Meaning |
|---|---|---|
| `SOURCE_FILE` | `VARCHAR` | Source filename. |
| `SOURCE_CONTENT_KEY` | `VARCHAR` | Identity of the ingested file content. |
| `SOURCE_FILE_LAST_MODIFIED` | `TIMESTAMP_NTZ` | Stage-reported file modification time. |
| `INGESTED_AT` | `TIMESTAMP_LTZ` | Bronze ingestion time; used for arrival precedence. |
| `SOURCE_ROW_INDEX` | `NUMBER(38,0)` | Zero-based position of this occurrence in the JSON `data` array. |
| `SOURCE_SID` | `VARCHAR` | Parsed Socrata `:sid`. |
| `SOURCE_RECORD_ID` | `VARCHAR` | Parsed Socrata `:id`. |
| `SOURCE_UPDATED_AT_EPOCH` | `NUMBER(38,0)` | Parsed source `:updated_at` epoch value; retained as metadata, not used as the Silver winner order. |
| `SOURCE_RECORD` | `VARIANT` | Original positional source row payload. |
| `SOURCE_SCHEMA_COMPATIBLE` | `BOOLEAN` | Whether the document matches the expected 28-field ordered contract. |
| `INVALID_REASON_CODES` | `VARCHAR` | Pipe-delimited validation reasons; empty string means no invalid reason was found. |
| `IS_VALID` | `BOOLEAN` | True when the occurrence has no validation reason. |

The parsed table also contains all 20 typed vehicle fields from section 1.2. Invalid occurrences remain available in `EV_CARS.QUARANTINE.DT_EV_POPULATION_INVALID`, with payload, lineage, and reason codes.

### 3.2 Current valid record and duplicate selection

Object: `EV_CARS.CURATED.DT_EV_POPULATION_CURRENT`. It contains one valid winner per `DOL_VEHICLE_ID`. The winner order is:

1. `INGESTED_AT` descending;
2. `SOURCE_FILE` ascending;
3. `SOURCE_CONTENT_KEY` ascending;
4. `SOURCE_ROW_INDEX` descending.

This is deterministic **arrival precedence**, not a claim that the selected row is the latest business version. The source `:updated_at` value is retained but is not currently used to choose the winner. `VIN_1_10` is not unique and is not used as the key.

`EV_CARS.CURATED.V_EV_POPULATION_DUPLICATE_SELECTION` exposes duplicated valid occurrences and their winner/loser rank. `EV_CARS.CURATED.V_EV_POPULATION_RECONCILIATION` accounts for source occurrences as current winners, valid duplicate losers, or quarantined invalid occurrences.

## 4. Gold model and measures

### 4.1 Dimensions

| Object | Column | Snowflake type | Meaning |
|---|---|---|---|
| `EV_CARS.GOLD.DT_DIM_GEOGRAPHY` | `GEO_KEY` | `VARCHAR` | Deterministic SHA-256 hash of the geography descriptor combination. |
|  | `STATE`, `COUNTY`, `CITY`, `ZIP_CODE` | `VARCHAR` | Observed state, county, city, and postal-code attributes. |
|  | `LEGISLATIVE_DISTRICT` | `NUMBER(38,0)` | Observed legislative district. |
|  | `ELECTRIC_UTILITY`, `CENSUS_TRACT` | `VARCHAR` | Observed utility territory and census tract. |
|  | `COMPUTED_COUNTY_REGION_ID`, `COMPUTED_CONGRESSIONAL_REGION_ID`, `COMPUTED_LEGISLATIVE_REGION_ID` | `VARCHAR` | Socrata computed geography identifiers, retained as text in Silver. |
| `EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE` | `VEHICLE_PROFILE_KEY` | `VARCHAR` | Deterministic SHA-256 hash of the vehicle-profile combination. |
|  | `MAKE`, `MODEL`, `EV_TYPE`, `CAFV_TYPE` | `VARCHAR` | Observed manufacturer, model, vehicle type, and CAFV classification. |
|  | `MODEL_YEAR`, `ELECTRIC_RANGE`, `BASE_MSRP` | `NUMBER(38,0)` | Observed year, electric range, and reported base MSRP. |

### 4.2 Fact

Object: `EV_CARS.GOLD.DT_FACT_EV_POPULATION`. Grain: one row per current valid `DOL_VEHICLE_ID`.

| Column | Snowflake type | Meaning |
|---|---|---|
| `DOL_VEHICLE_ID` | `VARCHAR` | Vehicle key inherited from Silver. |
| `GEO_KEY` | `VARCHAR` | Hash key for the geography descriptor. |
| `VEHICLE_PROFILE_KEY` | `VARCHAR` | Hash key for the vehicle profile descriptor. |
| `VEHICLE_COUNT` | `NUMBER(1,0)` | Constant 1 at the vehicle-row grain; aggregate this to count observed vehicles. |
| `ELECTRIC_RANGE` | `NUMBER(38,0)` | Reported electric range. |
| `BASE_MSRP` | `NUMBER(38,0)` | Reported base MSRP; zero values are retained. |
| `GEOCODED_LOCATION` | `GEOGRAPHY` | Parsed source geospatial point. |
| `SOURCE_FILE` | `VARCHAR` | Winning occurrence's source file. |
| `SOURCE_CONTENT_KEY` | `VARCHAR` | Winning occurrence's file content key. |
| `SOURCE_FILE_LAST_MODIFIED` | `TIMESTAMP_NTZ` | Winning occurrence's file modification timestamp. |
| `INGESTED_AT` | `TIMESTAMP_LTZ` | Winning occurrence's ingestion timestamp. |
| `SOURCE_ROW_INDEX` | `NUMBER(38,0)` | Winning occurrence's source-array index. |
| `SOURCE_SID` | `VARCHAR` | Winning occurrence's Socrata row ID. |
| `SOURCE_RECORD_ID` | `VARCHAR` | Winning occurrence's Socrata record ID. |
| `SOURCE_UPDATED_AT_EPOCH` | `NUMBER(38,0)` | Winning occurrence's source update metadata. |

### 4.3 Aggregate views

| View | Grain | Measures and interpretation |
|---|---|---|
| `V_EV_POPULATION_BY_GEOGRAPHY` | State, county, city | `VEHICLE_COUNT`; `DATASET_SHARE_PERCENT` is the group's share of this observed dataset snapshot, not market share or fleet adoption. |
| `V_EV_TYPE_MIX_BY_GEOGRAPHY` | State, county, city, EV type | `VEHICLE_COUNT`; `GEOGRAPHY_SHARE_PERCENT` is the EV-type share within that geography. |
| `V_EV_MAKE_MODEL_YEAR` | Make, model, model year, EV type | Vehicle count, average electric range, count of positive MSRP values, and `AVG_POSITIVE_BASE_MSRP`. The average excludes zero and null MSRP values. |
| `V_CAFV_CLASSIFICATION_BY_GEOGRAPHY` | State, CAFV classification | `VEHICLE_COUNT`; `STATE_SHARE_PERCENT` is the classification share within each state. |

## 5. Iceberg vehicle-state history

Object: `EV_CARS.GOLD.ICEBERG_EV_POPULATION`, a Snowflake-managed Iceberg table. It stores observed versions keyed by `DOL_VEHICLE_ID`; `STATE_HASH` fingerprints the selected state attributes. `VALID_FROM` is inclusive and `VALID_TO` is exclusive. Both are based on `INGESTED_AT` as observation time, not a business-effective timestamp. `IS_CURRENT` identifies the open version.

| Column | Snowflake type | Meaning |
|---|---|---|
| `DOL_VEHICLE_ID` | `VARCHAR` | Vehicle key. |
| `GEO_KEY`, `VEHICLE_PROFILE_KEY`, `STATE_HASH` | `VARCHAR` | Gold descriptor keys and fingerprint of the selected state attributes. |
| `STATE`, `COUNTY`, `CITY`, `ZIP_CODE`, `MAKE`, `MODEL`, `EV_TYPE`, `CAFV_TYPE` | `VARCHAR` | Selected geographic and vehicle attributes for this version. |
| `MODEL_YEAR`, `ELECTRIC_RANGE`, `BASE_MSRP` | `NUMBER(38,0)` | Selected numeric vehicle attributes. |
| `VEHICLE_COUNT` | `NUMBER(1,0)` | Constant 1 at the vehicle-version grain. |
| `SOURCE_FILE`, `SOURCE_CONTENT_KEY`, `SOURCE_SID`, `SOURCE_RECORD_ID` | `VARCHAR` | File and source-record provenance. |
| `SOURCE_FILE_LAST_MODIFIED`, `INGESTED_AT`, `VALID_FROM`, `VALID_TO` | `TIMESTAMP_LTZ(6)` | File timestamp, ingestion/observation time, and version interval bounds. `VALID_TO` is nullable for the current version. |
| `SOURCE_ROW_INDEX`, `SOURCE_UPDATED_AT_EPOCH` | `NUMBER(38,0)` | Source-array occurrence index and source update epoch metadata. |
| `IS_CURRENT` | `BOOLEAN` | True for the open/current observed version. |

This history records states observed by the pipeline. It does not establish when a change became effective in the real world.

## 6. Operational and data-quality metadata

These objects store run/check metadata, not vehicle facts.

| Object | Column | Snowflake type | Meaning |
|---|---|---|---|
| `EV_CARS.RAW.BRONZE_PIPELINE_RUN_LOG` | `RUN_ID`, `PIPELINE_NAME`, `PROCEDURE_NAME`, `RUN_STATUS`, `ERROR_MESSAGE`, `RECONCILIATION_STATUS`, `SOURCE_FILE`, `SOURCE_CONTENT_KEY` | `VARCHAR` | Run identifiers, procedure/source identity, outcome, reconciliation, and error details. |
|  | `SOURCE_FILE_LAST_MODIFIED` | `TIMESTAMP_NTZ` | Stage-reported source file modification time. |
|  | `STARTED_AT`, `FINISHED_AT` | `TIMESTAMP_LTZ` | Bronze run start and finish times. |
|  | `EXPECTED_RECORD_COUNT`, `ACTUAL_RECORD_COUNT`, `EXPECTED_COLUMN_COUNT`, `ACTUAL_COLUMN_COUNT`, `BRONZE_DOCUMENT_COUNT`, `BRONZE_ROWS_INSERTED` | `NUMBER(38,0)` | Expected and observed file/ingestion counts. |
| `EV_CARS.RAW.BRONZE_PIPELINE_EVENT_LOG` | `RUN_ID`, `EVENT_NAME`, `EVENT_STATUS` | `VARCHAR` | Run link and event identity/outcome. |
|  | `EVENT_NUMBER` | `NUMBER(38,0)` | Event order within the Bronze run. |
|  | `EVENT_AT` | `TIMESTAMP_LTZ` | Event timestamp. |
|  | `DETAILS` | `VARIANT` | Event-specific structured details. |
| `EV_CARS.ANALYTICS.ORCHESTRATION_RUN_LOG` | `PIPELINE_RUN_ID`, `PIPELINE_NAME`, `RUN_STATUS`, `BRONZE_RUN_ID`, `BRONZE_STATUS`, `SILVER_STATUS`, `GOLD_STATUS`, `DATA_QUALITY_STATUS`, `ERROR_MESSAGE` | `VARCHAR` | Top-level run identity, child Bronze run, per-layer statuses, and error. `GOLD_STATUS` is added by the later Gold migration script. |
|  | `STARTED_AT`, `FINISHED_AT` | `TIMESTAMP_LTZ` | Pipeline run start and finish times. |
|  | `RESULT_DETAILS` | `VARIANT` | Structured run result. |
| `EV_CARS.ANALYTICS.ORCHESTRATION_EVENT_LOG` | `PIPELINE_RUN_ID`, `STEP_NAME`, `EVENT_STATUS` | `VARCHAR` | Parent run, step identity, and step outcome. |
|  | `EVENT_NUMBER` | `NUMBER(38,0)` | Event order within the pipeline run. |
|  | `EVENT_AT` | `TIMESTAMP_LTZ` | Event timestamp. |
|  | `DETAILS` | `VARIANT` | Event-specific structured details. |
| `EV_CARS.ANALYTICS.DATA_QUALITY_CHECK_RESULTS` | `PIPELINE_RUN_ID`, `CHECK_ID`, `CHECK_NAME`, `CATEGORY`, `DATA_LAYER`, `SEVERITY`, `STATUS` | `VARCHAR` | Run/check identity, classification, and result. |
|  | `OBSERVED_VALUE`, `EXPECTED_VALUE` | `NUMBER(38,6)` | Numeric observed and expected values when applicable. |
|  | `ISSUE_COUNT` | `NUMBER(38,0)` | Number of rows/issues represented by the check. |
|  | `CHECKED_AT` | `TIMESTAMP_LTZ` | Time the check result was recorded. |
|  | `DETAILS` | `VARIANT` | Structured check-specific metadata. |

### Quality rules represented in the pipeline

- **Schema and completeness:** the 28-field ordered source contract, required `DOL_VEHICLE_ID`, and optional-field completeness checks. Optional nulls are reported for review; they do not automatically reject a row.
- **Validity and quarantine:** incompatible source schema, missing vehicle key, invalid populated integer fields, and unparsable populated geospatial points receive reason codes and are quarantined.
- **Uniqueness and deduplication:** one current row per valid `DOL_VEHICLE_ID`; valid duplicate occurrences are visible through the duplicate-selection view.
- **Lineage and freshness:** required source file/content key, ingestion time, and source row index are checked. Bronze freshness remains `NOT_CONFIGURED` until a freshness SLA is agreed.
- **Cross-layer reconciliation:** `BRONZE_TO_SILVER_ROW_COUNT`, `SILVER_CLASSIFICATION_RECONCILIATION`, and `SILVER_TO_GOLD_ROW_COUNT` compare declared/parsed occurrences, Silver winner/duplicate/quarantine accounting, and Silver current rows versus Gold fact rows.
- **Business review:** `ELECTRIC_RANGE_POSITIVE` is currently a warning-level review check. It is measured but does not reject records because applicability must be interpreted by EV type.

## 7. Maintenance

Update this document when the source contract, SQL transformations, data model, or business definitions change. Keep the SQL DDL and procedure definitions as the executable source of truth; this document is their consolidated human-readable reference.
