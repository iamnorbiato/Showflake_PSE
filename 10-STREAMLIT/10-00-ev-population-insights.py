"""EV Population Insights — Streamlit presentation app.

Run this file as a Streamlit in Snowflake app in EV_CARS.ANALYTICS with
WH_HIRE_ME_SNOW selected. The app reads governed Gold views/tables and keeps
all business aggregation in Snowflake SQL.

Insights presented:
  1. Geographic concentration by state and county.
  2. Observed BEV/PHEV composition.
  3. Most represented makes and models.
  4. Positive-range and positive source-MSRP metrics by EV type.

The source is a dataset snapshot. It does not support fleet-adoption rates or
historical registration trends. Model year is not an observation date.
"""

import html

import pandas as pd
import streamlit as st
from snowflake.snowpark.context import get_active_session


st.set_page_config(
    page_title="EV Population | Insights",
    page_icon="⚡",
    layout="wide",
    initial_sidebar_state="expanded",
)

st.markdown(
    """<style>
    .stApp{background:#090f17;color:#edf4ff}
    [data-testid=stHeader]{background:rgba(9,15,23,.94)}
    [data-testid=stSidebar]{background:#0e1724}
    .block-container{max-width:1600px;padding:1.5rem 1.2rem 1rem}
    [data-testid=stHorizontalBlock]{gap:.85rem}
    .block-container{padding-top:2.5rem}
    .section{font-size:1.02rem;font-weight:800;margin:.6rem 0 .4rem}
    .note{font-size:.75rem;color:#9cadc2}
    </style>""",
    unsafe_allow_html=True,
)


@st.cache_resource
def snowflake_session():
    return get_active_session()


@st.cache_data(ttl=300, show_spinner=False)
def query(sql: str, params: tuple = ()) -> pd.DataFrame:
    return snowflake_session().sql(sql, params=list(params)).to_pandas()


def safe_number(value, default=0.0) -> float:
    if value is None or pd.isna(value):
        return default
    return float(value)


@st.cache_data(ttl=300, show_spinner=False)
def get_states() -> list[str]:
    rows = query(
        """SELECT DISTINCT STATE
           FROM EV_CARS.GOLD.V_EV_POPULATION_BY_GEOGRAPHY
           WHERE STATE IS NOT NULL
           ORDER BY STATE"""
    )
    return rows["STATE"].astype(str).tolist()


def state_predicate(state: str, alias: str) -> tuple[str, tuple]:
    if state == "All states":
        return "", ()
    return f" AND {alias}.STATE = ?", (state,)


def insight_header(title: str, description: str) -> None:
    st.markdown(
        f"<div class='section'>{html.escape(title)}</div>"
        f"<div class='note'>{html.escape(description)}</div>",
        unsafe_allow_html=True,
    )


try:
    states = get_states()
except Exception as exc:
    st.error("Could not read the governed Gold objects. Check app role access and refresh Gold.")
    st.exception(exc)
    st.stop()

if not states:
    st.warning("Gold currently has no rows to present. Refresh the Gold Dynamic Tables and retry.")
    st.stop()

with st.sidebar:
    st.markdown("### Analysis scope")
    selected_state = st.selectbox("State", ["All states", *states])
    if st.button("Refresh displayed data", use_container_width=True):
        st.cache_data.clear()
        st.rerun()
    st.caption("The filter changes the observed dataset scope; it does not estimate market adoption.")


st.title("EV Population | Data Insights")
st.caption("GOVERNED GOLD · Observed electric-vehicle population and source-reported characteristics")

geo_filter, geo_params = state_predicate(selected_state, "G")
type_filter, type_params = state_predicate(selected_state, "G")
profile_filter, profile_params = state_predicate(selected_state, "G")

scope_where = "WHERE 1=1" + geo_filter
metrics = query(
    f"""SELECT COUNT(*) AS OBSERVED_VEHICLES,
               COUNT(DISTINCT G.STATE) AS STATES_REPRESENTED,
               COUNT_IF(P.EV_TYPE = 'Battery Electric Vehicle (BEV)') AS BEV_COUNT,
               COUNT_IF(P.EV_TYPE = 'Plug-in Hybrid Electric Vehicle (PHEV)') AS PHEV_COUNT
        FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
        JOIN EV_CARS.GOLD.DT_DIM_GEOGRAPHY G ON F.GEO_KEY = G.GEO_KEY
        JOIN EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE P
          ON F.VEHICLE_PROFILE_KEY = P.VEHICLE_PROFILE_KEY
        {scope_where}""",
    geo_params,
)
metric_row = {} if metrics.empty else metrics.iloc[0].to_dict()
observed = int(safe_number(metric_row.get("OBSERVED_VEHICLES")))
bev = int(safe_number(metric_row.get("BEV_COUNT")))
phev = int(safe_number(metric_row.get("PHEV_COUNT")))
states_count = int(safe_number(metric_row.get("STATES_REPRESENTED")))

kpis = st.columns(4)
kpis[0].metric("Observed vehicles", f"{observed:,}")
kpis[1].metric("BEV", f"{bev:,}", f"{bev / observed:.1%} of selected rows" if observed else "")
kpis[2].metric("PHEV", f"{phev:,}", f"{phev / observed:.1%} of selected rows" if observed else "")
kpis[3].metric("States represented", f"{states_count:,}")


st.markdown("---")
left, right = st.columns(2)

with left:
    insight_header(
        "1. Geographic concentration",
        "Count of valid vehicles by observed state and county; the chart shows the top 15 groups.",
    )
    geography = query(
        f"""SELECT G.STATE || ' — ' || COALESCE(G.COUNTY, 'Unknown') AS STATE_COUNTY,
                   SUM(F.VEHICLE_COUNT) AS OBSERVED_VEHICLES
            FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
            JOIN EV_CARS.GOLD.DT_DIM_GEOGRAPHY G ON F.GEO_KEY = G.GEO_KEY
            WHERE 1=1 {geo_filter}
            GROUP BY G.STATE, G.COUNTY
            ORDER BY OBSERVED_VEHICLES DESC
            LIMIT 15""",
        geo_params,
    )
    if geography.empty:
        st.info("No geographic rows match this selection.")
    else:
        st.bar_chart(geography.set_index("STATE_COUNTY"), y="OBSERVED_VEHICLES", color="#38d7e8", horizontal=True)

with right:
    insight_header(
        "2. EV type composition",
        "BEV/PHEV counts and share within the selected observed dataset scope.",
    )
    ev_mix = query(
        f"""SELECT P.EV_TYPE,
                   SUM(F.VEHICLE_COUNT) AS OBSERVED_VEHICLES,
                   ROUND(100.0 * SUM(F.VEHICLE_COUNT) /
                     NULLIF(SUM(SUM(F.VEHICLE_COUNT)) OVER (), 0), 2) AS SCOPE_SHARE_PERCENT
            FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
            JOIN EV_CARS.GOLD.DT_DIM_GEOGRAPHY G ON F.GEO_KEY = G.GEO_KEY
            JOIN EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE P
              ON F.VEHICLE_PROFILE_KEY = P.VEHICLE_PROFILE_KEY
            WHERE 1=1 {type_filter}
            GROUP BY P.EV_TYPE
            ORDER BY OBSERVED_VEHICLES DESC""",
        type_params,
    )
    if ev_mix.empty:
        st.info("No EV type rows match this selection.")
    else:
        st.bar_chart(ev_mix.set_index("EV_TYPE"), y="OBSERVED_VEHICLES", color="#a684ff")
        st.dataframe(
            ev_mix,
            use_container_width=True,
            hide_index=True,
            column_config={
                "EV_TYPE": st.column_config.TextColumn("EV type"),
                "OBSERVED_VEHICLES": st.column_config.NumberColumn("Vehicles", format="%,d"),
                "SCOPE_SHARE_PERCENT": st.column_config.NumberColumn("Scope share", format="%.2f%%"),
            },
        )

st.markdown("---")
left, right = st.columns(2)

with left:
    insight_header(
        "3. Most represented makes and models",
        "Top 15 make/model combinations by current valid vehicle count.",
    )
    models = query(
        f"""SELECT P.MAKE || ' ' || P.MODEL AS MAKE_MODEL,
                  SUM(F.VEHICLE_COUNT) AS OBSERVED_VEHICLES
           FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
           JOIN EV_CARS.GOLD.DT_DIM_GEOGRAPHY G ON F.GEO_KEY = G.GEO_KEY
           JOIN EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE P
             ON F.VEHICLE_PROFILE_KEY = P.VEHICLE_PROFILE_KEY
           WHERE 1=1 {profile_filter}
           GROUP BY P.MAKE, P.MODEL
           ORDER BY OBSERVED_VEHICLES DESC
           LIMIT 15""",
        profile_params,
    )
    if models.empty:
        st.info("No make/model rows are available.")
    else:
        st.bar_chart(models.set_index("MAKE_MODEL"), y="OBSERVED_VEHICLES", color="#f4bd58", horizontal=True)

with right:
    insight_header(
        "4. Range and source-reported MSRP by EV type",
        "Averages include positive source values only; coverage counts show how many rows contribute.",
    )
    characteristics = query(
        f"""SELECT P.EV_TYPE,
                   COUNT(*) AS OBSERVED_VEHICLES,
                   COUNT_IF(F.ELECTRIC_RANGE > 0) AS VEHICLES_WITH_POSITIVE_RANGE,
                   ROUND(AVG(IFF(F.ELECTRIC_RANGE > 0, F.ELECTRIC_RANGE, NULL)), 1)
                     AS AVG_POSITIVE_ELECTRIC_RANGE,
                   COUNT_IF(F.BASE_MSRP > 0) AS VEHICLES_WITH_POSITIVE_MSRP,
                   ROUND(AVG(IFF(F.BASE_MSRP > 0, F.BASE_MSRP, NULL)), 2)
                     AS AVG_POSITIVE_BASE_MSRP
            FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
            JOIN EV_CARS.GOLD.DT_DIM_GEOGRAPHY G ON F.GEO_KEY = G.GEO_KEY
            JOIN EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE P
              ON F.VEHICLE_PROFILE_KEY = P.VEHICLE_PROFILE_KEY
            WHERE 1=1 {profile_filter}
            GROUP BY P.EV_TYPE
            ORDER BY P.EV_TYPE""",
        profile_params,
    )
    if characteristics.empty:
        st.info("No vehicle characteristics match this selection.")
    else:
        st.dataframe(
            characteristics,
            use_container_width=True,
            hide_index=True,
            column_config={
                "EV_TYPE": st.column_config.TextColumn("EV type"),
                "OBSERVED_VEHICLES": st.column_config.NumberColumn("Vehicles", format="%,d"),
                "VEHICLES_WITH_POSITIVE_RANGE": st.column_config.NumberColumn("Positive range rows", format="%,d"),
                "AVG_POSITIVE_ELECTRIC_RANGE": st.column_config.NumberColumn("Avg positive range", format="%.1f mi"),
                "VEHICLES_WITH_POSITIVE_MSRP": st.column_config.NumberColumn("Positive MSRP rows", format="%,d"),
                "AVG_POSITIVE_BASE_MSRP": st.column_config.NumberColumn("Avg positive MSRP", format="$%,.2f"),
            },
        )


st.markdown(
    "<div class='note' style='margin-top:1rem'>Source: EV_CARS Gold fact, dimensions, and aggregate views. "
    "Counts and percentages describe this observed dataset snapshot, not total fleet adoption or market share. "
    "The source does not provide a reliable historical registration series; model year is not a time trend. "
    "BASE_MSRP is source-reported and is not a current market price.</div>",
    unsafe_allow_html=True,
)
