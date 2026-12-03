# EV Population Snowflake Data Engineering Exercise

This repository contains the SQL-first implementation of the official
Snowflake SI Partner Solutions Engineer data engineering exercise.

## Source dataset

`ElectricVehiclePopulationData.json` is the challenge input. The source file is
kept outside Git because it is large; place it in the Snowflake stage using the
documented upload workflow.

## Project layout

```text
01-FOUNDATION/       Account objects and Snowflake session setup
02-BRONZE/           Raw ingestion
03-SILVER/           Parsing, cleansing, validation, deduplication
04-DATA_QUALITY/     Quality rules and monitoring
05-ORCHESTRATION/    Streams, tasks, and SQL procedures
06-GOLD/             Business-ready dimensions, facts, aggregates
07-ICEBERG/          Open table format implementation and notes
08-DATA_SHARING/     Secure sharing configuration
09-SEMANTIC_MODEL/   Governed semantic layer for conversational analytics
10-STREAMLIT/        Python presentation and interaction layer
```

## SQL-first convention

Snowflake SQL is the primary language for DDL, ingestion, transformations,
quality checks, orchestration, analytics, Iceberg, sharing, and semantic
objects. Python is reserved for Streamlit presentation and interaction.

## Foundation execution order

See `01-FOUNDATION/README.md`. Each SQL file includes its purpose, scope,
creation date, author, and execution order in its header.

## Trial-account limitations

Features blocked by the current Snowflake Trial account will be prepared and
documented as not executed. The repository must distinguish implemented,
validated, and prepared-only components.
