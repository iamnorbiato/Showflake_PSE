
"""EV Population Insights — Streamlit in Snowflake presentation app.

Run in EV_CARS.ANALYTICS with WH_HIRE_ME_SNOW. Reads governed Gold tables/views.
The source is a dataset snapshot: it does not support fleet-adoption rates or
historical registration trends. Model year is not an observation date.
"""
import base64
import html

import pandas as pd
import streamlit as st
from snowflake.snowpark.context import get_active_session

st.set_page_config(page_title="EV Population | Insights", page_icon="⚡", layout="wide")

BEV, PHEV = "#4cc9f0", "#a684ff"
BEV_NAME = "Battery Electric Vehicle (BEV)"
PHEV_NAME = "Plug-in Hybrid Electric Vehicle (PHEV)"

st.markdown("""<style>
.stApp{background:#07111d;color:#edf4ff}[data-testid=stHeader]{background:#07111d}
.block-container{max-width:1740px;padding:3.6rem 1.15rem 1.5rem}
.nav{display:flex;align-items:center;gap:8px;flex-wrap:wrap;border-bottom:1px solid #1d3046;padding:0 .3rem .6rem;margin-bottom:.4rem}
.brand{font-size:1.45rem;font-weight:800;color:#fff;padding-right:18px;margin-right:8px;border-right:1px solid #2b4865}
.brand span{color:#4cc9f0}
.tab{padding:.45rem 1.1rem;font-size:.88rem;color:#c3d3e6;border-radius:8px}
.tab.active{background:#14283d;color:#fff;font-weight:750;border-bottom:2px solid #4cc9f0}
.card{box-sizing:border-box;border:1px solid #243b54;border-radius:12px;background:#0d1a29;padding:1.1rem 1.3rem}
.grid{display:flex;flex-wrap:wrap;gap:14px;margin-bottom:14px;align-items:stretch}
.hero{flex:1 1 100%;min-height:150px;padding:1.5rem 2rem;background-repeat:no-repeat;background-position:right bottom;background-size:auto 100%}
.hero-title{font-size:1.9rem;font-weight:850;color:#fff;line-height:1.2}
.hero-sub{color:#b4c6da;font-size:.95rem;margin-top:.5rem}
.accent{width:66px;height:4px;border-radius:3px;background:#4cc9f0;margin-top:1rem}
.kpi{flex:1 1 220px}
.kpi-label{font-size:.78rem;color:#93a8c0;font-weight:700;text-transform:uppercase}
.kpi-value{font-size:2.1rem;font-weight:850;color:#fff;line-height:1.25}
.wide{flex:3 1 560px}.side{flex:2 1 400px}
.title{font-size:1.08rem;font-weight:800;color:#fff}
.muted{color:#93a8c0;font-size:.76rem}
.callout{margin:.7rem 0;padding:.5rem .8rem;border-radius:8px;background:#102f47;border:1px solid #24597e;color:#bfe9ff;font-size:.82rem}
.bar{display:grid;grid-template-columns:minmax(120px,34%) 1fr 112px;gap:12px;align-items:center;margin:7px 0;font-size:.78rem}
.bar .name{white-space:nowrap;overflow:hidden;text-overflow:ellipsis;color:#e3eefb}
.bar .num{text-align:right;color:#fff;font-weight:750;white-space:nowrap}
.bar .num small{color:#93a8c0;font-weight:500}
.track{height:10px;border-radius:8px;background:#1c3049;overflow:hidden}
.fill{height:10px;border-radius:8px}
.donut{display:flex;justify-content:center;margin:.8rem 0}
.donut img{width:230px;max-width:100%}
.legend{display:flex;justify-content:space-between;gap:10px;border-top:1px solid #1d3046;padding:.65rem 0;font-size:.84rem}
.dot{display:inline-block;width:10px;height:10px;border-radius:50%;margin-right:8px}
.compare{display:flex;gap:12px;margin-top:.8rem;flex-wrap:wrap}
.type{flex:1 1 160px;border:1px solid #34506c;border-radius:10px;background:#132233;padding:.9rem 1rem}
.stat{font-size:1.65rem;font-weight:850;color:#fff;margin:.7rem 0 .2rem}
</style>""", unsafe_allow_html=True)


def data_uri(svg):
    return "data:image/svg+xml;base64," + base64.b64encode(svg.encode()).decode()


MOUNTAIN = data_uri(
    "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 420 170'>"
    "<path d='M0 170L110 100L150 115L260 25L310 75L345 60L420 110V170Z' fill='#17406b' opacity='.8'/>"
    "<path d='M260 25L228 51L248 47L257 62L270 49L289 55Z' fill='#cfe8ff' opacity='.85'/>"
    "<path d='M60 170L180 105L230 135L330 90L420 150V170Z' fill='#0e2744'/></svg>")


# ───────────────────────────── Data ─────────────────────────────
@st.cache_resource
def snowflake_session():
    return get_active_session()


@st.cache_data(ttl=300, show_spinner=False)
def query(sql: str, params: tuple = ()) -> pd.DataFrame:
    return snowflake_session().sql(sql, params=list(params)).to_pandas()


def number(value) -> float:
    return 0.0 if value is None or pd.isna(value) else float(value)


def share(part, total) -> float:
    return 100 * part / total if total else 0.0


try:
    states = query("""SELECT DISTINCT STATE FROM EV_CARS.GOLD.V_EV_POPULATION_BY_GEOGRAPHY
        WHERE STATE IS NOT NULL ORDER BY STATE""")["STATE"].astype(str).tolist()
except Exception as exc:
    st.error("Could not read the governed Gold objects. Check app role access and refresh Gold.")
    st.exception(exc)
    st.stop()

if not states:
    st.warning("Gold currently has no rows to present. Refresh the Gold Dynamic Tables and retry.")
    st.stop()

# ───────────────────────────── Navigation, hero, filter ─────────────────────────────
st.markdown(
    "<div class='nav'><div class='brand'><span>❄</span> snowflake</div>"
    "<div class='tab'>EV Population</div><div class='tab'>Pipeline Observability</div>"
    "<div class='tab active'>Analytics</div><div class='tab'>Data</div><div class='tab'>FinOps</div></div>",
    unsafe_allow_html=True)

filter_col, button_col, _ = st.columns([2, 1, 5])
with filter_col:
    selected_state = st.selectbox("State", ["All states", *states])
with button_col:
    st.write("")
    st.write("")
    if st.button("Refresh data"):
        st.cache_data.clear()
        st.rerun()

st.markdown(
    f"<div class='grid'><div class='card hero' style=\"background-image:url('{MOUNTAIN}')\">"
    "<div class='hero-title'>EV Population Data Insights</div>"
    f"<div class='hero-sub'>Governed Gold data · Scope: <b>{html.escape(selected_state)}</b></div>"
    "<div class='accent'></div></div></div>",
    unsafe_allow_html=True)

where, params = "WHERE 1=1", ()
if selected_state != "All states":
    where, params = "WHERE G.STATE = ?", (selected_state,)

base = f"""FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION F
    JOIN EV_CARS.GOLD.DT_DIM_GEOGRAPHY G ON F.GEO_KEY = G.GEO_KEY
    JOIN EV_CARS.GOLD.DT_DIM_VEHICLE_PROFILE P ON F.VEHICLE_PROFILE_KEY = P.VEHICLE_PROFILE_KEY
    {where}"""

metrics = query(f"""SELECT COUNT(*) AS OBSERVED_VEHICLES,
    COUNT(DISTINCT G.STATE) AS STATES_REPRESENTED,
    COUNT_IF(P.EV_TYPE = '{BEV_NAME}') AS BEV_COUNT,
    COUNT_IF(P.EV_TYPE = '{PHEV_NAME}') AS PHEV_COUNT {base}""", params).iloc[0]
observed = int(number(metrics["OBSERVED_VEHICLES"]))
bev = int(number(metrics["BEV_COUNT"]))
phev = int(number(metrics["PHEV_COUNT"]))

geography = query(f"""SELECT G.STATE || ' — ' || COALESCE(G.COUNTY, 'Unknown') AS LABEL,
    SUM(F.VEHICLE_COUNT) AS OBSERVED_VEHICLES {base}
    GROUP BY G.STATE, G.COUNTY ORDER BY OBSERVED_VEHICLES DESC LIMIT 10""", params)

models = query(f"""SELECT P.MAKE || ' ' || P.MODEL AS LABEL,
    SUM(F.VEHICLE_COUNT) AS OBSERVED_VEHICLES {base}
    GROUP BY P.MAKE, P.MODEL ORDER BY OBSERVED_VEHICLES DESC LIMIT 10""", params)

characteristics = query(f"""SELECT P.EV_TYPE, COUNT(*) AS OBSERVED_VEHICLES,
    COUNT_IF(F.ELECTRIC_RANGE > 0) AS VEHICLES_WITH_POSITIVE_RANGE,
    ROUND(AVG(IFF(F.ELECTRIC_RANGE > 0, F.ELECTRIC_RANGE, NULL)), 1) AS AVG_POSITIVE_ELECTRIC_RANGE,
    COUNT_IF(F.BASE_MSRP > 0) AS VEHICLES_WITH_POSITIVE_MSRP,
    ROUND(AVG(IFF(F.BASE_MSRP > 0, F.BASE_MSRP, NULL)), 2) AS AVG_POSITIVE_BASE_MSRP {base}
    GROUP BY P.EV_TYPE ORDER BY P.EV_TYPE""", params)


# ───────────────────────────── KPIs ─────────────────────────────
def kpi(title, value, note, color):
    return (f"<div class='card kpi' style='border-top:3px solid {color}'><div class='kpi-label'>{title}</div>"
            f"<div class='kpi-value'>{value}</div><div class='muted'>{note}</div></div>")


st.markdown(
    "<div class='grid'>"
    + kpi("Observed vehicles", f"{observed:,}", "Valid rows in the selected scope", "#ffd84d")
    + kpi("Battery electric (BEV)", f"{bev:,}", f"{share(bev, observed):.1f}% of selected rows", BEV)
    + kpi("Plug-in hybrid (PHEV)", f"{phev:,}", f"{share(phev, observed):.1f}% of selected rows", PHEV)
    + kpi("States represented", f"{int(number(metrics['STATES_REPRESENTED'])):,}", "Distinct observed states", "#7df0c4")
    + "</div>", unsafe_allow_html=True)


# ───────────────────────────── Charts ─────────────────────────────
def ranking(data, color):
    top = number(data["OBSERVED_VEHICLES"].max())
    out = []
    for label, count in zip(data["LABEL"], data["OBSERVED_VEHICLES"]):
        name = html.escape(str(label))
        out.append(
            f"<div class='bar'><div class='name' title='{name}'>{name}</div>"
            f"<div class='track'><div class='fill' style='width:{share(number(count), top):.1f}%;background:{color}'></div></div>"
            f"<div class='num'>{int(number(count)):,} <small>{share(number(count), observed):.1f}%</small></div></div>")
    return "".join(out)


def ranking_card(css, title, subtitle, data, color, noun):
    if data.empty:
        body = "<div class='callout'>No rows match this selection.</div>"
    else:
        first = data.iloc[0]
        body = (f"<div class='callout'><b>{html.escape(str(first['LABEL']))}</b> is the leading {noun}, with "
                f"{share(number(first['OBSERVED_VEHICLES']), observed):.1f}% of the selected vehicles.</div>"
                + ranking(data, color))
    return f"<div class='card {css}'><div class='title'>{title}</div><div class='muted'>{subtitle}</div>{body}</div>"


def donut():
    # circumference 100, so each arc length equals its percentage
    bev_pct, phev_pct = share(bev, observed), share(phev, observed)
    ring = "<circle cx='21' cy='21' r='15.915' fill='none' stroke-width='5' "
    svg = ("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 42 42' font-family='sans-serif' text-anchor='middle'>"
           f"{ring}stroke='#1c3049'/>"
           f"{ring}stroke='{BEV}' stroke-dasharray='{bev_pct:.2f} {100 - bev_pct:.2f}' stroke-dashoffset='25'/>"
           f"{ring}stroke='{PHEV}' stroke-dasharray='{phev_pct:.2f} {100 - phev_pct:.2f}' stroke-dashoffset='{25 - bev_pct:.2f}'/>"
           f"<text x='21' y='22' font-size='6.5' font-weight='bold' fill='#fff'>{bev_pct:.1f}%</text>"
           "<text x='21' y='27' font-size='3' fill='#93a8c0'>BEV</text></svg>")
    return f"<div class='donut'><img src='{data_uri(svg)}' alt='BEV and PHEV composition'></div>"


def legend(color, name, count):
    return (f"<div class='legend'><span><span class='dot' style='background:{color}'></span>{name}</span>"
            f"<b>{count:,} · {share(count, observed):.1f}%</b></div>")


st.markdown(
    "<div class='grid'>"
    + ranking_card("wide", "Geographic concentration", "Top 10 state / county groups · % of selected vehicles",
                   geography, BEV, "county")
    + "<div class='card side'><div class='title'>EV type composition</div>"
    + "<div class='muted'>BEV and PHEV within the selected scope</div>"
    + donut() + legend(BEV, BEV_NAME, bev) + legend(PHEV, PHEV_NAME, phev)
    + "</div></div>", unsafe_allow_html=True)


def type_card(record, color, short):
    total = number(record["OBSERVED_VEHICLES"])

    def block(value, caption, covered):
        pct = share(number(covered), total)
        return (f"<div class='stat'>{value}</div><div class='muted'>{caption}</div>"
                f"<div class='track' style='margin:.4rem 0 .25rem'><div class='fill' style='width:{pct:.1f}%;background:{color}'></div></div>"
                f"<div class='muted'>Coverage: {int(number(covered)):,} of {int(total):,} ({pct:.1f}%)</div>")

    rng = record["AVG_POSITIVE_ELECTRIC_RANGE"]
    msrp = record["AVG_POSITIVE_BASE_MSRP"]
    return (f"<div class='type' style='border-top:3px solid {color}'><b>{short}</b>"
            + block("—" if pd.isna(rng) else f"{float(rng):.1f} mi", "Average positive electric range",
                    record["VEHICLES_WITH_POSITIVE_RANGE"])
            + block("—" if pd.isna(msrp) else f"${float(msrp):,.0f}", "Average positive source MSRP",
                    record["VEHICLES_WITH_POSITIVE_MSRP"])
            + "</div>")


types = {BEV_NAME: (BEV, "BEV"), PHEV_NAME: (PHEV, "PHEV")}
type_cards = "".join(
    type_card(r, *types.get(r["EV_TYPE"], ("#93a8c0", html.escape(str(r["EV_TYPE"])))))
    for _, r in characteristics.iterrows())

st.markdown(
    "<div class='grid'>"
    + ranking_card("wide", "Most represented makes and models", "Top 10 make / model combinations",
                   models, "#f4bd58", "model")
    + "<div class='card side'><div class='title'>Range and source-reported MSRP</div>"
    + "<div class='muted'>Averages use positive source values only. Check coverage before comparing.</div>"
    + f"<div class='compare'>{type_cards}</div></div></div>", unsafe_allow_html=True)

# ───────────────────────────── Detail tables ─────────────────────────────
with st.expander("View data tables"):
    for title, data in (("Geography", geography), ("Makes and models", models),
                        ("Range and MSRP by EV type", characteristics)):
        st.markdown(f"**{title}**")
        st.dataframe(data, use_container_width=True, hide_index=True)

st.caption("Counts and percentages describe this observed dataset snapshot, not total fleet adoption or market share. "
           "Model year is not a time trend. BASE_MSRP is source-reported and is not a current market price.")
