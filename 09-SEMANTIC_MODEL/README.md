# Semantic model

## Purpose

Define a governed business vocabulary over Gold so that a future conversational
analytics client can interpret questions consistently. The semantic model is
authored as a native Snowflake Semantic View in SQL. Snowflake recommends
Semantic Views for new semantic definitions; this keeps the project SQL-first
and avoids a parallel legacy semantic-model YAML artifact.

## Semantic contract

The semantic view is `EV_CARS.GOLD.SV_EV_POPULATION_INTELLIGENCE`.

| Logical object | Gold source | Grain / meaning |
|---|---|---|
| `FACT` | `GOLD.DT_FACT_EV_POPULATION` | One current valid row per `DOL_VEHICLE_ID`. |
| `GEO` | `GOLD.DT_DIM_GEOGRAPHY` | One distinct observed geography descriptor combination. |
| `PROFILE` | `GOLD.DT_DIM_VEHICLE_PROFILE` | One distinct observed vehicle profile combination. |

`FACT.GEO_KEY` relates to `GEO.GEO_KEY`; `FACT.VEHICLE_PROFILE_KEY` relates to
`PROFILE.VEHICLE_PROFILE_KEY`. The model defines these keys for semantic joins;
the existing Data Quality checks remain responsible for testing the physical
referential integrity.

### Metrics

| Metric | Definition and caveat |
|---|---|
| `OBSERVED_VEHICLES` | Sum of `VEHICLE_COUNT`; count in this dataset snapshot, not total fleet size. |
| `VEHICLES_WITH_POSITIVE_RANGE` | Count of records with positive source-reported electric range. |
| `AVG_POSITIVE_ELECTRIC_RANGE` | Average of positive source-reported range values only; report coverage when useful. |
| `VEHICLES_WITH_POSITIVE_MSRP` | Count of records with positive source-reported base MSRP. |
| `AVG_POSITIVE_BASE_MSRP` | Average among positive MSRP values only; not a current market price. |

### Dimensions

Geography: `STATE`, `COUNTY`, `CITY`, `ZIP_CODE`.

Vehicle profile: `MAKE`, `MODEL`, `MODEL_YEAR`, `EV_TYPE`, `CAFV_TYPE`.

Synonyms include common English and Portuguese terms for the main business
dimensions and vehicle count. Technical lineage fields remain outside the
business vocabulary.

## Interpretation boundaries

- Counts and shares describe the observed dataset, not all registered EVs or
  market adoption. No fleet denominator is available.
- The source is primarily Washington State and is not nationally representative.
- `MODEL_YEAR` describes the vehicle; it is not an observation timestamp.
- Source update metadata is lineage, not a reliable fleet-history event series.
- Zero/non-positive range and MSRP values are excluded from positive-only
  averages. Coverage metrics make the included population visible.
- `BASE_MSRP` is source-reported and must not be presented as current selling
  price or transaction revenue.

## SQL execution order

Run in sequence:

| Order | File | Purpose |
|---|---|---|
| 1 | `09-00-create-ev-population-semantic-view.sql` | Define logical tables, relationships, dimensions, metrics, Analyst guidance, and representative verified queries. |
| 2 | `09-01-review-semantic-view.sql` | Inspect the semantic view and declared metadata. |
| 3 | `09-02-validate-semantic-queries.sql` | Run deterministic SQL equivalents for representative business questions. |
| 4 | `09-03-create-ev-population-agent.sql` | Create the Snowsight Cortex Agent and attach the semantic view through Cortex Analyst. |
| 5 | `09-04-review-ev-population-agent.sql` | Inspect the saved Agent object and configuration metadata. |

Gold objects must be refreshed before this sequence. These scripts do not
refresh Gold. The Agent creation script saves its configuration but does not run
a prompt.

## Conversational analytics readiness

The Semantic View includes `AI_SQL_GENERATION`, `AI_QUESTION_CATEGORIZATION`,
synonyms, comments, and representative `AI_VERIFIED_QUERIES`. The Agent object
`EV_CARS.ANALYTICS.AGT_EV_POPULATION_INTELLIGENCE` is configured with the
`EV_Population_Analyst` tool, the Gold semantic view, and
`WH_HIRE_ME_SNOW`; it is intended to appear under **AI & ML > Agents** in
Snowsight, with a Preview/playground comparable to the NYC Mobility Agent.

The SQL validation script provides executable reference queries so their
results can be reviewed against Gold; the registered examples must not be
presented as runtime-tested Cortex answers. Run a sample prompt in the Agent
Preview to determine whether the current trial account permits execution, and
record the exact outcome. Agent configuration, Cortex Analyst execution, and
any Streamlit chat interface are separate states. Saving the Agent object does
not prove that the LLM can run, and enabling AI later may require account
eligibility, feature access, privileges, and billing configuration.

## Why native Semantic View SQL

The model is small and directly represents the existing Gold star schema.
Native SQL keeps the semantic definition versioned with the other Snowflake
objects, supports dimensions, metrics, synonyms, comments, Analyst guidance,
and verified-query examples, and avoids introducing a second transformation
framework. A separate legacy YAML model is not needed for this V-0.

## Representative Build Prompt

The following prompt reconstructs the scope and constraints used to guide this
layer. It is representative and is not a claim that this text was submitted
verbatim to Cortex Code.

```text
Create a SQL-first Snowflake Semantic View for the existing EV_CARS Gold layer,
then create a Snowsight Cortex Agent that uses it through Cortex Analyst.
Use the one-row-per-current-valid-DOL_VEHICLE_ID Gold fact and its geography
and vehicle-profile dimensions, joined only through the existing deterministic
Gold keys. Define clear business dimensions and metrics for observed vehicle
counts, positive electric-range coverage and average, and positive source-MSRP
coverage and average. Include English and Portuguese synonyms, descriptions,
Cortex Analyst SQL-generation and question-categorization guidance, and
representative verified-query examples. Configure the agent with an
EV_Population_Analyst tool that points to the semantic view and uses
WH_HIRE_ME_SNOW; include concise response rules and suggested questions.

Do not describe dataset counts as total fleet adoption or market share. Do not
infer time trends from model year or source update metadata. Exclude zero or
non-positive range and MSRP values from positive-only averages, show their
coverage, and describe MSRP as source-reported rather than a current market
price. Keep SQL validation separate from Agent Preview execution. Save the
Agent configuration even if the trial account prevents a prompt from running;
record the actual Preview outcome and do not claim conversational AI was
validated unless it actually runs.
```
