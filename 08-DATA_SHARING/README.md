# Data sharing

## Purpose

Publish a small, governed data product from Gold to another Snowflake account
through a direct share. Snowflake Secure Data Sharing gives the consumer
read-only access without copying the shared data into the consumer account.

## Shared objects and boundary

The share exposes four secure aggregate views in `EV_CARS.SHARING`:

| Secure view | Gold source | Content |
|---|---|---|
| `V_EV_POPULATION_BY_GEOGRAPHY` | `GOLD.V_EV_POPULATION_BY_GEOGRAPHY` | Observed vehicle counts and dataset shares by state, county, and city. |
| `V_EV_TYPE_MIX_BY_GEOGRAPHY` | `GOLD.V_EV_TYPE_MIX_BY_GEOGRAPHY` | BEV/PHEV counts and within-geography shares. |
| `V_EV_MAKE_MODEL_YEAR` | `GOLD.V_EV_MAKE_MODEL_YEAR` | Counts, range, and positive-MSRP metrics by make/model/year. |
| `V_CAFV_CLASSIFICATION_BY_GEOGRAPHY` | `GOLD.V_CAFV_CLASSIFICATION_BY_GEOGRAPHY` | Counts and within-state shares by CAFV classification. |

Bronze, Silver, raw JSON, and row-level vehicle records are not included. The
share is `EV_CARS_GOLD_AGGREGATES_SHARE`.

## Execution order

Run in sequence:

| Order | File | Purpose |
|---|---|---|
| 1 | `08-00-create-sharing-schema.sql` | Create the consumer-facing schema. |
| 2 | `08-01-create-secure-gold-views.sql` | Create secure wrappers over the selected Gold views. |
| 3 | `08-02-create-gold-direct-share.sql` | Create the share and grant access to its database, schema, and secure views. |
| 4 | `08-03-review-gold-share.sql` | Review grants, secure-view status, and provider-side contents. |

The share-creation role must be `ACCOUNTADMIN` or have the global `CREATE
SHARE` privilege, with the required grant authority on the shared database.
Provider sharing is enabled by default for most accounts, but not all; if share
creation or grants are rejected as unavailable, that capability must be
checked with Snowflake Support.

## Consumer account and validation boundary

The SQL creates and populates the provider-side share but intentionally does
not add a consumer account. A recipient's Snowflake account locator is required
for `ALTER SHARE ... ADD ACCOUNTS`, and direct shares are limited to consumer
accounts in the same Snowflake region. No consumer-side query can be claimed
until a consumer account is added and imports the share.

After obtaining the consumer account locator, add it with:

```sql
ALTER SHARE EV_CARS_GOLD_AGGREGATES_SHARE
  ADD ACCOUNTS = <CONSUMER_ACCOUNT_IDENTIFIER>;
```

Replace `<CONSUMER_ACCOUNT_IDENTIFIER>` with the actual account locator or
organization/account identifier before running the statement.

The consumer then creates a database from the share and grants access to its
own roles. That consumer-side workflow is outside the provider SQL files and
requires access to a second Snowflake account.

#### DB example to be created in the consumer account

```sql
CREATE DATABASE EV_CARS_SHARED
  FROM SHARE DMWEOMG.TI45300.EV_CARS_GOLD_AGGREGATES_SHARE;
```

#### Check views "shared"

```sql
SHOW VIEWS IN SCHEMA EV_CARS_SHARED.SHARING;
```


## Representative Build Prompt

The following prompt summarizes the design scope for this layer. It is
representative and is not a claim that this text was submitted verbatim to
Cortex Code.

> Create a SQL-first Snowflake direct share for the EV Population exercise.
> Publish only selected Gold aggregates through secure views in a dedicated
> consumer-facing schema. Include geography, EV type, make/model/year, and CAFV
> summaries; exclude Bronze, Silver, raw JSON, and row-level vehicle records.
> Create the share, grant only database/schema usage and SELECT on the secure
> views, then provide ordered SQL to review secure-view status and share grants.
> Do not hard-code or invent a consumer account locator; document that consumer
> attachment and cross-account validation require a real account in the same
> region.
