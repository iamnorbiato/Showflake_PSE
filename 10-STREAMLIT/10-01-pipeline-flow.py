"""EV Population Pipeline Flow — Streamlit observability app.

Run as a separate Streamlit in Snowflake app in EV_CARS.ANALYTICS, with
WH_HIRE_ME_SNOW selected. The app is read-only: it queries existing run logs,
Data Quality results, and layer objects. It does not start the pipeline or
refresh Dynamic Tables.

The current SQL orchestrator records Bronze, Silver, Gold, and Data Quality.
Analytics, Semantic Model, and Iceberg are shown as downstream object/data
snapshots because they are not execution steps recorded by that procedure.
"""

import html

import pandas as pd
import streamlit as st
from snowflake.snowpark.context import get_active_session


st.set_page_config(
    page_title="EV Population | Pipeline Flow",
    page_icon="⚙️",
    layout="wide",
    initial_sidebar_state="collapsed",
)

st.markdown(
    """<style>
    .stApp{background:#090f17;color:#edf4ff}
    [data-testid=stHeader]{background:rgba(9,15,23,.94)}
    .block-container{max-width:1700px;padding:1.3rem 1.2rem 1rem}
    [data-testid=stHorizontalBlock]{gap:.75rem}
    .note{font-size:.78rem;color:#9cadc2}
    .hero{border:1px solid #263c55;border-left:5px solid #32d6e6;border-radius:12px;
      padding:1rem 1.2rem;background:linear-gradient(110deg,#101e2e,#0b121c);margin-bottom:1rem}
    .eyebrow{color:#60e0e8;font-size:.72rem;font-weight:800;letter-spacing:.12em}
    .stage{border:1px solid #2c3c52;border-radius:10px;padding:.85rem;background:#101925;min-height:135px}
    .stage-name{font-size:.95rem;font-weight:800;color:#edf4ff}
    .stage-state{font-size:.72rem;color:#60d9c2;font-weight:700;margin:.3rem 0}
    .stage-detail{font-size:.74rem;color:#a9b9cc;line-height:1.45}
    </style>""",
    unsafe_allow_html=True,
)


@st.cache_resource
def snowflake_session():
    return get_active_session()


@st.cache_data(ttl=60, show_spinner=False)
def query(sql: str, params: tuple = ()) -> pd.DataFrame:
    return snowflake_session().sql(sql, params=list(params)).to_pandas()


def scalar(value, default=0):
    if value is None or pd.isna(value):
        return default
    return value


def safe_query(sql: str, params: tuple = ()) -> pd.DataFrame:
    try:
        return query(sql, params)
    except Exception:
        return pd.DataFrame()


def latest_row(sql: str, params: tuple = ()) -> dict:
    frame = safe_query(sql, params)
    return {} if frame.empty else frame.iloc[0].to_dict()


def show_step(column, number: str, title: str, status: str, metric: str, note: str):
    with column:
        st.markdown(
            f"<div class='stage'><div class='eyebrow'>{number}</div>"
            f"<div class='stage-name'>{html.escape(title)}</div>"
            f"<div class='stage-state'>{html.escape(status)}</div>"
            f"<div class='stage-detail'><b>{html.escape(metric)}</b><br>{html.escape(note)}</div></div>",
            unsafe_allow_html=True,
        )


st.markdown(
    "<div class='hero'><div class='eyebrow'>NORBASTORE · DATA PLATFORM</div>"
    "<h1 style='margin:.25rem 0'>EV Population Pipeline Overview</h1>"
    "<div class='note'>Ingestion, transformation, quality, analytics, semantic model, and Iceberg state</div></div>",
    unsafe_allow_html=True,
)

if st.button("Refresh dashboard", type="secondary"):
    st.cache_data.clear()
    st.rerun()

pipeline = latest_row(
    """SELECT PIPELINE_RUN_ID, RUN_STATUS, STARTED_AT, FINISHED_AT,
              BRONZE_RUN_ID, BRONZE_STATUS, SILVER_STATUS, GOLD_STATUS,
              DATA_QUALITY_STATUS, ERROR_MESSAGE
       FROM EV_CARS.ANALYTICS.ORCHESTRATION_RUN_LOG
       ORDER BY STARTED_AT DESC
       LIMIT 1"""
)
pipeline_id = pipeline.get("PIPELINE_RUN_ID")
bronze_run_id = pipeline.get("BRONZE_RUN_ID")
stage_events = safe_query(
    """SELECT STEP_NAME, EVENT_STATUS
       FROM EV_CARS.ANALYTICS.ORCHESTRATION_EVENT_LOG
       WHERE PIPELINE_RUN_ID = ?
       QUALIFY ROW_NUMBER() OVER (PARTITION BY STEP_NAME ORDER BY EVENT_NUMBER DESC) = 1""",
    (pipeline_id,) if pipeline_id else ("",),
)
stage_status = (
    dict(zip(stage_events["STEP_NAME"], stage_events["EVENT_STATUS"]))
    if not stage_events.empty
    else {}
)

if pipeline:
    run_cols = st.columns(4)
    run_cols[0].metric("Latest pipeline run", str(pipeline_id)[:8])
    run_cols[1].metric("Outcome", str(scalar(pipeline.get("RUN_STATUS"), "UNKNOWN")))
    run_cols[2].metric("Started", str(scalar(pipeline.get("STARTED_AT"), "—")))
    run_cols[3].metric("Finished", str(scalar(pipeline.get("FINISHED_AT"), "Running / not recorded")))
else:
    st.warning("No orchestration run is available, or this app role cannot read ORCHESTRATION_RUN_LOG.")


# Read each stage independently so an unavailable optional layer does not hide other statuses.
bronze = latest_row(
    """SELECT RUN_ID, SOURCE_FILE, RUN_STATUS, STARTED_AT, FINISHED_AT,
              ACTUAL_RECORD_COUNT, BRONZE_ROWS_INSERTED, RECONCILIATION_STATUS
       FROM EV_CARS.RAW.BRONZE_PIPELINE_RUN_LOG
       WHERE RUN_ID = ?""",
    (bronze_run_id,) if bronze_run_id else ("",),
)
if not bronze:
    bronze = latest_row(
        """SELECT RUN_ID, SOURCE_FILE, RUN_STATUS, STARTED_AT, FINISHED_AT,
                  ACTUAL_RECORD_COUNT, BRONZE_ROWS_INSERTED, RECONCILIATION_STATUS
           FROM EV_CARS.RAW.BRONZE_PIPELINE_RUN_LOG
           ORDER BY STARTED_AT DESC LIMIT 1"""
    )
bronze_raw = latest_row("SELECT COUNT(*) AS ROWS_COUNT FROM EV_CARS.RAW.RAW_EV_POPULATION_DOCUMENT")

silver = latest_row("""SELECT BRONZE_SOURCE_OCCURRENCES, SILVER_WINNERS,
                            VALID_DUPLICATES_SUPERSEDED, QUARANTINED_OCCURRENCES,
                            RECONCILIATION_STATUS
                     FROM EV_CARS.CURATED.V_EV_POPULATION_RECONCILIATION""")
gold = latest_row(
    """SELECT COUNT(*) AS FACT_ROWS,
              COUNT(DISTINCT DOL_VEHICLE_ID) AS DISTINCT_VEHICLES,
              MAX(INGESTED_AT) AS LATEST_SOURCE_INGESTION
       FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION"""
)
analytics = latest_row(
    """SELECT COUNT(*) AS GEOGRAPHY_GROUPS,
              COALESCE(SUM(VEHICLE_COUNT), 0) AS VEHICLES_IN_GEOGRAPHY_VIEW
       FROM EV_CARS.GOLD.V_EV_POPULATION_BY_GEOGRAPHY"""
)
iceberg = latest_row(
    """SELECT COUNT(*) AS TOTAL_VERSIONS,
              COALESCE(COUNT_IF(IS_CURRENT), 0) AS CURRENT_VERSIONS,
              COALESCE(COUNT_IF(NOT IS_CURRENT), 0) AS CLOSED_VERSIONS,
              MAX(INGESTED_AT) AS LATEST_OBSERVATION
       FROM EV_CARS.GOLD.ICEBERG_EV_POPULATION"""
)

# SHOW statements are used for saved metadata state; they do not execute the Agent or an LLM.
semantic_views = safe_query("SHOW SEMANTIC VIEWS LIKE 'SV_EV_POPULATION_INTELLIGENCE' IN SCHEMA EV_CARS.GOLD")
agents = safe_query("SHOW AGENTS LIKE 'AGT_EV_POPULATION_INTELLIGENCE' IN SCHEMA EV_CARS.ANALYTICS")
semantic_configured = not semantic_views.empty
agent_configured = not agents.empty


st.markdown("### End-to-end landscape")
cols = st.columns(6)
show_step(
    cols[0], "01", "Bronze", str(scalar(bronze.get("RUN_STATUS"), "NOT RECORDED")),
    f"{int(scalar(bronze_raw.get('ROWS_COUNT'), 0)):,} raw rows",
    f"{scalar(bronze.get('SOURCE_FILE'), 'No file recorded')}",
)
show_step(
    cols[1], "02", "Silver", str(scalar(pipeline.get("SILVER_STATUS"), stage_status.get("SILVER_REFRESH", "NOT RECORDED"))),
    f"{int(scalar(silver.get('SILVER_WINNERS'), 0)):,} current rows",
    f"Reconciliation: {scalar(silver.get('RECONCILIATION_STATUS'), 'unavailable')}",
)
show_step(
    cols[2], "03", "Gold", str(scalar(pipeline.get("GOLD_STATUS"), stage_status.get("GOLD_REFRESH", "NOT RECORDED"))),
    f"{int(scalar(gold.get('FACT_ROWS'), 0)):,} fact rows",
    "One current valid row per DOL Vehicle ID",
)
show_step(
    cols[3], "04", "Analytics", "AVAILABLE" if analytics else "UNAVAILABLE",
    f"{int(scalar(analytics.get('GEOGRAPHY_GROUPS'), 0)):,} geography groups",
    "Gold aggregate views",
)
show_step(
    cols[4], "05", "Semantic", "CONFIGURED" if semantic_configured else "NOT FOUND",
    "Semantic View + Agent" if agent_configured and semantic_configured else
    ("Semantic View" if semantic_configured else "No semantic metadata"),
    "Configuration only; this does not prove Cortex/LLM execution",
)
show_step(
    cols[5], "06", "Iceberg", "AVAILABLE" if iceberg else "NOT FOUND",
    f"{int(scalar(iceberg.get('CURRENT_VERSIONS'), 0)):,} current / "
    f"{int(scalar(iceberg.get('TOTAL_VERSIONS'), 0)):,} versions",
    "Historical vehicle states in the Iceberg table",
)


st.info(
    "Execution boundary: the current SQL orchestrator records Bronze, Silver, Gold, and Data Quality. "
    "Analytics views reflect Gold; Semantic View/Agent are configuration objects; the Iceberg MERGE is "
    "a separate operation. These downstream snapshots are not logged as steps in the orchestration run."
)


st.markdown("### Execution at a glance")
if pipeline:
    run_id = str(pipeline_id)
    started = scalar(pipeline.get("STARTED_AT"), "Unknown")
    outcome = str(scalar(pipeline.get("RUN_STATUS"), "UNKNOWN"))
    st.markdown(
        f"**Run `{html.escape(run_id)}`** · {html.escape(outcome)} · Started {html.escape(str(started))}"
    )

st.markdown("### Step-by-step execution timeline")
left, right = st.columns(2)
with left:
    st.markdown("**Orchestration events**")
    events = safe_query(
        """SELECT EVENT_NUMBER, STEP_NAME, EVENT_STATUS, EVENT_AT, DETAILS
           FROM EV_CARS.ANALYTICS.ORCHESTRATION_EVENT_LOG
           WHERE PIPELINE_RUN_ID = ?
           ORDER BY EVENT_NUMBER""",
        (pipeline_id,) if pipeline_id else ("",),
    )
    if events.empty:
        st.caption("No orchestration events are available for the latest run.")
    else:
        st.dataframe(events, use_container_width=True, hide_index=True, height=310)

with right:
    st.markdown("**Bronze ingestion events**")
    bronze_events = safe_query(
        """SELECT EVENT_NUMBER, EVENT_NAME, EVENT_STATUS, EVENT_AT, DETAILS
           FROM EV_CARS.RAW.BRONZE_PIPELINE_EVENT_LOG
           WHERE RUN_ID = ?
           ORDER BY EVENT_NUMBER""",
        (bronze_run_id,) if bronze_run_id else ("",),
    )
    if bronze_events.empty:
        st.caption("No Bronze event timeline is available for this run.")
    else:
        st.dataframe(bronze_events, use_container_width=True, hide_index=True, height=310)


st.markdown("### Data Quality outcome")
quality = safe_query(
    """SELECT STATUS, COUNT(*) AS CHECK_COUNT
       FROM EV_CARS.ANALYTICS.DATA_QUALITY_CHECK_RESULTS
       WHERE PIPELINE_RUN_ID = ?
       GROUP BY STATUS
       ORDER BY STATUS""",
    (pipeline_id,) if pipeline_id else ("",),
)
if quality.empty:
    st.caption("No Data Quality checks are linked to the latest pipeline run.")
else:
    qcols = st.columns(max(1, len(quality)))
    for index, row in quality.reset_index(drop=True).iterrows():
        qcols[index].metric(str(row["STATUS"]), int(row["CHECK_COUNT"]))

with st.expander("Layer details and interpretation"):
    st.markdown(
        f"- **Bronze:** {int(scalar(bronze.get('ACTUAL_RECORD_COUNT'), 0)):,} source records in the latest load record; "
        f"{int(scalar(bronze.get('BRONZE_ROWS_INSERTED'), 0)):,} rows inserted in that run.\n"
        f"- **Silver:** {int(scalar(silver.get('SILVER_WINNERS'), 0)):,} current winners; "
        f"{int(scalar(silver.get('VALID_DUPLICATES_SUPERSEDED'), 0)):,} duplicate occurrences; "
        f"{int(scalar(silver.get('QUARANTINED_OCCURRENCES'), 0)):,} quarantined occurrences.\n"
        f"- **Gold:** {int(scalar(gold.get('FACT_ROWS'), 0)):,} fact rows; latest source ingestion: "
        f"{html.escape(str(scalar(gold.get('LATEST_SOURCE_INGESTION'), 'not available')))}.\n"
        f"- **Analytics:** {int(scalar(analytics.get('VEHICLES_IN_GEOGRAPHY_VIEW'), 0)):,} vehicles represented "
        "across the geography aggregate.\n"
        f"- **Iceberg:** {int(scalar(iceberg.get('CLOSED_VERSIONS'), 0)):,} closed historical versions."
    )


st.markdown(
    "<div class='note' style='margin-top:1rem'>Read-only view of EV_CARS run logs and current data-layer objects. "
    "Refresh dashboard clears this app's cache only; it does not execute the pipeline, refresh Dynamic Tables, "
    "or merge data into Iceberg.</div>",
    unsafe_allow_html=True,
)
