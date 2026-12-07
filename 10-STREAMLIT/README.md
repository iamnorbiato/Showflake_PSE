# Streamlit data-insights app

## Purpose

Present four business insights from the governed EV Population Gold layer in a
simple Streamlit app:

1. Geographic concentration by state and county.
2. Observed BEV/PHEV composition.
3. Most represented makes and models.
4. Positive electric-range and source-reported MSRP metrics by EV type.

The app reads Gold objects in Snowflake. It keeps aggregation and business
logic in SQL; Python handles filters, presentation, and chart rendering.

## Source objects

- `EV_CARS.GOLD.DT_FACT_EV_POPULATION`
- `EV_CARS.GOLD.DT_DIM_GEOGRAPHY`
- `EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE`

Refresh the Gold Dynamic Tables before opening the app if the underlying
dataset has changed. The app's refresh button clears Streamlit's five-minute
query cache; it does not refresh Snowflake Dynamic Tables.

## Deployment

Create a Streamlit in Snowflake app from
`10-00-ev-population-insights.py` in database `EV_CARS`, schema `ANALYTICS`,
using warehouse `WH_HIRE_ME_SNOW`. The app's execution role needs access to the
listed Gold objects, warehouse, and `SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY`.
Grant `SNOWFLAKE.USAGE_VIEWER` to the app execution role for the usage history;
the app displays an explanatory message if the role does not have access.

## FinOps panel

The panel shows the last seven days of hourly warehouse usage rolled up by day
for `WH_HIRE_ME_SNOW`. It includes compute and cloud-services credits. The
metering view can lag by up to three hours. These are warehouse-level credits,
including all workloads that use the warehouse, and they are not a USD invoice
amount. Total usage can differ from billed credits after cloud-services
adjustments. The app refresh button clears its cache but does not change
warehouse metering or refresh any Dynamic Table.

## Interpretation boundaries

- Counts and shares describe the observed dataset snapshot, not all registered
  EVs, fleet adoption, or market share.
- The source is primarily Washington State and is not nationally
  representative.
- `MODEL_YEAR` describes the vehicle and is not an observation timestamp.
- `BASE_MSRP` is source-reported; positive-value averages are not current market
  prices. The app shows positive-value counts alongside averages.
- The current source does not support year-over-year registration trends.

## Scope

This is the data-insights presentation app. A separate Streamlit dashboard for
pipeline execution and Data Quality history will be built as the next
presentation layer. The PDF also requests conversational Streamlit analytics;
the Cortex Agent and Semantic View are configured in item 09, while an actual
chat interaction remains subject to the trial account's AI feature access.

## Representative Build Prompt

The following prompt reconstructs the scope and constraints used to guide this
Streamlit V-0. It is representative and is not a claim that this text was
submitted verbatim to Cortex Code.

```text
Build a simple Streamlit in Snowflake app to present four insights from the
existing EV_CARS Gold layer: geographic concentration by state/county,
observed BEV/PHEV composition, leading make/model combinations, and positive
electric-range and source-reported MSRP metrics by EV type. Use the active
Snowflake session and query the existing governed Gold facts, dimensions, and
aggregate views. Keep aggregation and business rules in SQL; use Python only
for presentation, a state filter, and charts/tables. Add concise metric cards
and clear labels. Do not imply fleet adoption, market share, current vehicle
prices, or a historical registration trend. Explain that model year is not an
observation date and show positive-value coverage with positive-only averages.
Keep this app focused on business data insights; build pipeline and quality
execution monitoring as a separate app later.
```
