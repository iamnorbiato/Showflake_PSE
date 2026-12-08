
"""Read-only EV Population pipeline overview for Streamlit in Snowflake."""
import base64
import html

import pandas as pd
import streamlit as st
from snowflake.snowpark.context import get_active_session

st.set_page_config(page_title="EV Population | Pipeline Overview", page_icon="⚙️", layout="wide")

# ───────────────────────────── Style ─────────────────────────────
st.markdown("""<style>
.stApp{background:#07111d;color:#edf4ff}[data-testid=stHeader]{background:#07111d}
.block-container{max-width:1740px;padding:3.6rem 1.15rem 1.5rem}
.nav{display:flex;align-items:center;gap:8px;flex-wrap:wrap;border-bottom:1px solid #1d3046;padding:0 .3rem .6rem;margin-bottom:.9rem}
.brand{font-size:1.45rem;font-weight:800;color:#fff;padding-right:18px;margin-right:8px;border-right:1px solid #2b4865}
.brand span{color:#4cc9f0}
.tab{padding:.45rem 1.1rem;font-size:.88rem;color:#c3d3e6;border-radius:8px}
.tab.active{background:#14283d;color:#fff;font-weight:750;border-bottom:2px solid #4cc9f0}
.top{display:flex;gap:14px;flex-wrap:wrap;margin-bottom:14px}
.card{box-sizing:border-box;border:1px solid #243b54;border-radius:12px;background:#0d1a29}
.hero{flex:1 1 480px;min-height:168px;padding:1.7rem 2rem;background-repeat:no-repeat;background-position:right bottom;background-size:auto 100%}
.hero-title{font-size:1.9rem;font-weight:850;color:#fff;line-height:1.2}
.hero-sub{color:#b4c6da;font-size:.95rem;margin-top:.55rem}
.accent{width:66px;height:4px;border-radius:3px;background:#4cc9f0;margin-top:1.1rem}
.finops{flex:1 1 480px;min-height:168px;padding:1rem 1.4rem}
.title{display:flex;align-items:center;gap:10px;font-size:1.08rem;font-weight:800;color:#fff}
.finbody{display:flex;gap:20px;margin-top:.8rem;flex-wrap:wrap}
.finnum{flex:1 1 220px}.big{font-size:1.8rem;font-weight:850;color:#fff}
.trend{flex:1 1 220px;border-left:1px solid #243b54;padding-left:18px}
.muted{color:#93a8c0;font-size:.74rem}
.flowbox{padding:1.4rem 1.1rem 1rem;margin-bottom:14px;overflow-x:auto}
.flowin{min-width:1000px}
.flow{display:flex;align-items:stretch}
.node{flex:1 1 0;min-width:0;border:1px solid #34506c;border-radius:10px;background:#132233;text-align:center;padding:.9rem .35rem .75rem;display:flex;flex-direction:column;align-items:center;justify-content:space-between;gap:8px;min-height:152px;box-sizing:border-box}
.node.src{border-color:#4cc9f0}
.node-title{font-size:.95rem;font-weight:800;color:#fff;line-height:1.2}
.arrow{align-self:center;flex:0 0 30px;text-align:center;color:#4cc9f0;font-size:1.4rem;font-weight:800}
.badge{display:inline-block;border-radius:999px;padding:.18rem .6rem;font-size:.68rem;font-weight:750;line-height:1.35;white-space:normal}
.ok{background:#11332c;color:#7df0c4;border:1px solid #1f5b4a}
.bad{background:#3a171d;color:#ff9aa5;border:1px solid #7a2e3a}
.warn{background:#362c12;color:#ffd978;border:1px solid #6d5920}
.info{background:#102f47;color:#8fdcff;border:1px solid #24597e}
.off{background:#1a2735;color:#a9bacd;border:1px solid #34475c}
.loop{position:relative;height:36px;margin:0 6.4%;border:3px solid #4cc9f0;border-top:0;border-radius:0 0 12px 12px}
.loop:before{content:'';position:absolute;left:-8px;top:-4px;border-left:6.5px solid transparent;border-right:6.5px solid transparent;border-bottom:9px solid #4cc9f0}
.loop span{position:absolute;left:50%;bottom:-15px;transform:translateX(-50%);background:#0d1a29;border:2px solid #4cc9f0;border-radius:9px;padding:.25rem 1.4rem;font-size:.78rem;font-weight:750;white-space:nowrap;color:#fff}
.loopgap{height:18px}
.run{display:flex;flex-wrap:wrap;align-items:center;justify-content:space-between;gap:12px;padding:.85rem 1.4rem;margin-bottom:14px;font-size:.86rem}
.run .item{display:flex;align-items:center;gap:9px}
.tl{padding:1rem 1.1rem;margin-bottom:10px;overflow-x:auto}
.tl table{width:100%;min-width:1000px;border-collapse:collapse;margin-top:.8rem;font-size:.8rem}
.tl th{background:#14253a;color:#c9d9ec;text-align:left;font-size:.7rem;padding:.55rem .7rem;border:0;text-transform:uppercase}
.tl td{padding:.48rem .7rem;border:0;border-bottom:1px solid #1d3046;color:#e3eefb;white-space:nowrap}
.tl tr{border:0}
.step{display:flex;align-items:center;gap:10px;font-weight:750}
.track{width:100%;min-width:200px;height:12px;border-radius:8px;background:#1c3049;overflow:hidden}
.fill{height:12px;border-radius:8px;background:#6fd6fa}
</style>""", unsafe_allow_html=True)

# ───────────────────────────── Icons ─────────────────────────────
ICONS = {
    "file": "<path d='M6 3h8l4 4v14H6z'/><path d='M14 3v4h4M10 12l-2 2 2 2M14 12l2 2-2 2'/>",
    "db": "<ellipse cx='12' cy='5' rx='7' ry='3'/><path d='M5 5v14c0 1.7 3.1 3 7 3s7-1.3 7-3V5M5 12c0 1.7 3.1 3 7 3s7-1.3 7-3'/>",
    "bars": "<path d='M5 21v-5M12 21V10M19 21V4' stroke-width='3'/>",
    "graph": "<circle cx='12' cy='12' r='3'/><circle cx='5' cy='5' r='2'/><circle cx='19' cy='6' r='2'/><circle cx='6' cy='19' r='2'/><circle cx='18' cy='19' r='2'/><path d='M10 10L6.5 6.5M14 10l3.5-2.5M10 14l-3 3.5M14 14l3 3.5'/>",
    "ice": "<path d='M12 3L2 20h20zM7 20l5-9 5 9M2 20l10-4 10 4'/>",
    "down": "<path d='M12 3v12M7 11l5 5 5-5M5 21h14'/>",
    "layers": "<path d='M12 3l9 5-9 5-9-5zM3 13l9 5 9-5M3 17l9 5 9-5'/>",
    "cube": "<path d='M12 3l8 4.5v9L12 21l-8-4.5v-9zM4 7.5l8 4.5 8-4.5M12 12v9'/>",
    "check": "<circle cx='12' cy='12' r='9'/><path d='M8 12l3 3 5-6'/>",
    "calendar": "<path d='M4 6h16v15H4zM4 10h16M8 3v5M16 3v5'/>",
    "clock": "<circle cx='12' cy='13' r='8'/><path d='M12 9v4l3 2M9 2h6'/>",
    "refresh": "<path d='M20 11a8 8 0 0 0-14-5L4 8M4 3v5h5M4 13a8 8 0 0 0 14 5l2-2M20 21v-5h-5'/>",
    "play": "<circle cx='12' cy='12' r='10'/><path d='M10 8l6 4-6 4z'/>",
    "car": "<path d='M3 17v-5l3-5h11l3 5 1 1v4h-3M3 17h3M10 17h4M4 12h16'/><circle cx='8' cy='17' r='2'/><circle cx='16' cy='17' r='2'/>",
}


def data_uri(svg):
    return "data:image/svg+xml;base64," + base64.b64encode(svg.encode()).decode()


def icon(name, color="#6fd6fa", size=20):
    svg = (f"<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='{color}' "
           f"stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round'>{ICONS[name]}</svg>")
    return f"<img src='{data_uri(svg)}' width='{size}' height='{size}' alt=''>"


MOUNTAIN = data_uri(
    "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 420 170'>"
    "<path d='M0 170L110 100L150 115L260 25L310 75L345 60L420 110V170Z' fill='#17406b' opacity='.8'/>"
    "<path d='M260 25L228 51L248 47L257 62L270 49L289 55Z' fill='#cfe8ff' opacity='.85'/>"
    "<path d='M60 170L180 105L230 135L330 90L420 150V170Z' fill='#0e2744'/></svg>")


# ───────────────────────────── Data ─────────────────────────────
@st.cache_resource
def session():
    return get_active_session()


@st.cache_data(ttl=60, show_spinner=False)
def query(sql, params=()):
    return session().sql(sql, params=list(params)).to_pandas()


def safe(sql, params=()):
    try:
        return query(sql, params)
    except Exception:
        return pd.DataFrame()


def row(sql, params=()):
    d = safe(sql, params)
    return {} if d.empty else d.iloc[0].to_dict()


def missing(x):
    return x is None or pd.isna(x)


def val(x, default=0):
    return default if missing(x) else x


def num(x):
    return "—" if missing(x) else f"{int(x):,}"


def clock(x):
    return "—" if missing(x) else pd.Timestamp(x).strftime("%I:%M:%S %p")


def seconds_between(start, end):
    if missing(start) or missing(end):
        return None
    return max((pd.Timestamp(end) - pd.Timestamp(start)).total_seconds(), 0)


def duration(sec):
    if sec is None:
        return "—"
    if sec < 60:
        return f"{sec:.0f} sec"
    minutes, rest = divmod(int(round(sec)), 60)
    return f"{minutes} min {rest} sec"


def tone(status):
    s = str(status).upper()
    # "bad" is tested first: MISMATCH contains MATCH, UNAVAILABLE contains AVAILABLE
    if any(k in s for k in ("FAIL", "ERROR", "MISMATCH", "UNAVAILABLE", "NOT FOUND")):
        return "bad"
    if any(k in s for k in ("SKIP", "NO_NEW", "WARN")):
        return "warn"
    if any(k in s for k in ("START", "RUNNING")):
        return "info"
    if any(k in s for k in ("SUCC", "COMPLETE", "PASS", "MATCH", "AVAILABLE", "CONFIGURED")):
        return "ok"
    return "off"


def label(status):
    s = str(status)
    return s if s == "—" else s.replace("_", " ").capitalize()


def badge(text, kind):
    mark = "✓ " if kind == "ok" else ""
    return f"<span class='badge {kind}'>{mark}{html.escape(str(text))}</span>"


finops = safe("""SELECT DATE_TRUNC('DAY',START_TIME)::DATE AS USAGE_DAY,
  CURRENT_DATE() AS TODAY,
  SUM(CREDITS_USED) AS TOTAL_CREDITS,SUM(CREDITS_USED_COMPUTE) AS COMPUTE_CREDITS
  FROM SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
  WHERE WAREHOUSE_NAME='WH_HIRE_ME_SNOW'
    AND START_TIME>=LEAST(DATE_TRUNC('MONTH',CURRENT_DATE()),DATEADD('DAY',-6,CURRENT_DATE()))
  GROUP BY 1 ORDER BY 1""")

p = row("""SELECT PIPELINE_RUN_ID,RUN_STATUS,STARTED_AT,FINISHED_AT,BRONZE_RUN_ID,
    BRONZE_STATUS,SILVER_STATUS,GOLD_STATUS,DATA_QUALITY_STATUS
    FROM EV_CARS.ANALYTICS.ORCHESTRATION_RUN_LOG ORDER BY STARTED_AT DESC LIMIT 1""")
pid = p.get("PIPELINE_RUN_ID")
bid = p.get("BRONZE_RUN_ID")

events = safe("""SELECT EVENT_NUMBER,STEP_NAME,EVENT_STATUS,EVENT_AT,DETAILS
 FROM EV_CARS.ANALYTICS.ORCHESTRATION_EVENT_LOG WHERE PIPELINE_RUN_ID=? ORDER BY EVENT_NUMBER""",
              (pid,) if pid else ("",))

run_bronze = row("""SELECT SOURCE_FILE,RUN_STATUS,ACTUAL_RECORD_COUNT,BRONZE_ROWS_INSERTED,RECONCILIATION_STATUS
 FROM EV_CARS.RAW.BRONZE_PIPELINE_RUN_LOG WHERE RUN_ID=?""", (bid,) if bid else ("",))
b = run_bronze or row("""SELECT SOURCE_FILE,RUN_STATUS,ACTUAL_RECORD_COUNT,BRONZE_ROWS_INSERTED,RECONCILIATION_STATUS
 FROM EV_CARS.RAW.BRONZE_PIPELINE_RUN_LOG ORDER BY STARTED_AT DESC LIMIT 1""")
s = row("""SELECT SILVER_WINNERS,QUARANTINED_OCCURRENCES,RECONCILIATION_STATUS
 FROM EV_CARS.CURATED.V_EV_POPULATION_RECONCILIATION""")
g = row("SELECT COUNT(*) N FROM EV_CARS.GOLD.DT_FACT_EV_POPULATION")
a = row("SELECT COUNT(*) N FROM EV_CARS.GOLD.V_EV_POPULATION_BY_GEOGRAPHY")
ice = row("""SELECT COUNT_IF(IS_CURRENT) CURRENT_N,COUNT_IF(NOT IS_CURRENT) CLOSED_N
 FROM EV_CARS.GOLD.ICEBERG_EV_POPULATION""")
sv = safe("SHOW SEMANTIC VIEWS LIKE 'SV_EV_POPULATION_INTELLIGENCE' IN SCHEMA EV_CARS.GOLD")
ag = safe("SHOW AGENTS LIKE 'AGT_EV_POPULATION_INTELLIGENCE' IN SCHEMA EV_CARS.ANALYTICS")


# ───────────────────────────── Navigation + header ─────────────────────────────
st.markdown(
    "<div class='nav'><div class='brand'><span>❄</span> snowflake</div>"
    f"<div class='tab'>{icon('car')}&nbsp; EV Population</div>"
    "<div class='tab active'>Pipeline Observability</div><div class='tab'>Analytics</div>"
    "<div class='tab'>Data</div><div class='tab'>FinOps</div></div>",
    unsafe_allow_html=True)


def sparkline(values):
    top = max(values) or 1
    pts = [(8 + i * 284 / (len(values) - 1), 68 - (v / top) * 56) for i, v in enumerate(values)]
    line = " ".join(f"{x:.1f},{y:.1f}" for x, y in pts)
    dots = "".join(f"<circle cx='{x:.1f}' cy='{y:.1f}' r='3.5' fill='#6fd6fa'/>" for x, y in pts)
    svg = ("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 300 76'>"
           f"<polygon points='8,72 {line} 292,72' fill='#6fd6fa' opacity='.12'/>"
           f"<polyline points='{line}' fill='none' stroke='#6fd6fa' stroke-width='2'/>{dots}</svg>")
    return f"<img src='{data_uri(svg)}' style='width:100%;max-width:340px' alt='7-day usage trend'>"


if finops.empty:
    fin_body = "<div class='muted' style='margin-top:1rem'>Usage history unavailable to app role or no recent records.</div>"
else:
    today = pd.Timestamp(finops["TODAY"].iloc[0]).normalize()
    daily = finops.assign(USAGE_DAY=pd.to_datetime(finops["USAGE_DAY"])).set_index("USAGE_DAY")
    daily = daily[["TOTAL_CREDITS", "COMPUTE_CREDITS"]].astype(float).fillna(0)
    month = daily[daily.index >= today.replace(day=1)]
    week = daily.reindex(pd.date_range(today - pd.Timedelta(days=6), today), fill_value=0)
    fin_body = (
        "<div class='finbody'><div class='finnum'>"
        f"<div><span class='big'>{month['TOTAL_CREDITS'].sum():.3f}</span> credits used this month</div>"
        f"<div style='margin:.35rem 0'>Last 7 days: <b>{week['TOTAL_CREDITS'].sum():.3f}</b> · "
        f"Compute: <b>{week['COMPUTE_CREDITS'].sum():.3f}</b></div>"
        "<div class='muted'>WH_HIRE_ME_SNOW, all workloads · up to 3h delay · credits, not USD</div></div>"
        "<div class='trend'><div class='muted'>7-day usage trend</div>"
        f"{sparkline(week['TOTAL_CREDITS'].tolist())}</div></div>")

st.markdown(
    f"<div class='top'><div class='card hero' style=\"background-image:url('{MOUNTAIN}')\">"
    "<div class='hero-title'>EV Population Pipeline Overview</div>"
    "<div class='hero-sub'>End-to-end ingestion and analytics</div><div class='accent'></div></div>"
    f"<div class='card finops'><div class='title'>{icon('db', size=30)} FinOps — Snowflake Credits</div>"
    f"{fin_body}</div></div>",
    unsafe_allow_html=True)


# ───────────────────────────── Data flow ─────────────────────────────
bronze_status = str(val(b.get("RUN_STATUS"), "NOT RECORDED"))
recon = b.get("RECONCILIATION_STATUS")
bronze_show = bronze_status if tone(bronze_status) == "bad" or missing(recon) else str(recon)

if s:
    silver_text = f"{num(s.get('SILVER_WINNERS'))} valid · {num(s.get('QUARANTINED_OCCURRENCES'))} quarantined"
    silver_kind = "bad" if tone(s.get("RECONCILIATION_STATUS")) == "bad" else "ok"
else:
    silver_text, silver_kind = "Unavailable", "bad"

if sv.empty:
    sem_text, sem_kind = "Not found", "bad"
else:
    sem_text, sem_kind = ("View configured", "warn") if ag.empty else ("View + Agent configured", "ok")

nodes = [
    ("file", "#ffffff", "Source JSON", "<span class='muted'>EV population data</span>"),
    ("db", "#f2a65a", "Bronze RAW", badge(label(bronze_show), tone(bronze_show))),
    ("db", "#e6eef8", "Silver Curated", badge(silver_text, silver_kind)),
    ("db", "#ffd84d", "Gold Model",
     badge(f"{num(g.get('N'))} vehicles", "ok") if g else badge("Unavailable", "bad")),
    ("bars", "#6fd6fa", "Analytics",
     badge(f"{num(a.get('N'))} geography groups", "ok") if a else badge("Unavailable", "bad")),
    ("graph", "#6fd6fa", "Semantic", badge(sem_text, sem_kind)),
    ("ice", "#6fd6fa", "Iceberg History",
     badge(f"{num(ice.get('CURRENT_N'))} current", "ok") if ice else badge("Unavailable", "bad")),
]
cards = []
for index, (ico, color, title, footer) in enumerate(nodes):
    css = "node src" if index == 0 else "node"
    cards.append(f"<div class='{css}'>{icon(ico, color, 42)}<div class='node-title'>{title}</div>{footer}</div>")

st.markdown(
    "<div class='card flowbox'><div class='flowin'><div class='flow'>"
    + "<div class='arrow'>→</div>".join(cards)
    + "</div><div class='loop'><span>Versioned history / reconciliation</span></div>"
    "<div class='loopgap'></div></div></div>",
    unsafe_allow_html=True)


# ───────────────────────────── Latest run ─────────────────────────────
outcome = str(val(p.get("RUN_STATUS"), "—"))
total_sec = seconds_between(p.get("STARTED_AT"), p.get("FINISHED_AT"))
started = "—" if missing(p.get("STARTED_AT")) else pd.Timestamp(p["STARTED_AT"]).strftime("%b %d, %Y, %I:%M %p")

st.markdown(
    f"<div class='card run'><div class='item title'>{icon('play', size=30)} Latest Run "
    f"{badge(label(outcome), tone(outcome))}</div>"
    f"<div class='item'>{icon('calendar')} {started}</div>"
    f"<div class='item'>{icon('clock')} Duration: {duration(total_sec)}</div>"
    f"<div class='item'>{icon('db')} {num(run_bronze.get('BRONZE_ROWS_INSERTED'))} records processed</div>"
    f"<div class='item'>{icon('refresh')} Run ID: {html.escape(str(pid)[:8]) if pid else '—'}</div></div>",
    unsafe_allow_html=True)


# ───────────────────────────── Execution timeline ─────────────────────────────
STEPS = [
    ("BRONZE", "down", "#6fd6fa", "Ingest", "Load EV population JSON to Bronze (RAW)"),
    ("SILVER_REFRESH", "layers", "#e6eef8", "Transform – Silver", "Validate, standardize, and curate to Silver"),
    ("DATA_QUALITY", "check", "#7df0c4", "Data Quality", "Run data quality checks"),
    ("GOLD_REFRESH", "cube", "#ffd84d", "Transform – Gold", "Build analytics model (Gold)"),
    (None, "bars", "#6fd6fa", "Analytics", "Gold aggregate views"),
    (None, "graph", "#6fd6fa", "Semantic", "Semantic view and agent configuration"),
    (None, "ice", "#6fd6fa", "Iceberg", "Versioned history (MERGE runs separately)"),
]


def step_info(name):
    """Return (status, start, end, seconds) for one step of the latest run."""
    if name is None:
        return "Not logged", None, None, None
    found = events[events["STEP_NAME"] == name] if not events.empty else events
    if found.empty:
        return "Not recorded", None, None, None
    status = str(found.iloc[-1]["EVENT_STATUS"])
    starts = found[found["EVENT_STATUS"] == "STARTED"]
    ends = found[found["EVENT_STATUS"] != "STARTED"]
    start = starts.iloc[0]["EVENT_AT"] if not starts.empty else None
    end = ends.iloc[-1]["EVENT_AT"] if not ends.empty else None
    return status, start, end, seconds_between(start, end)


rows = []
for name, ico, color, title, description in STEPS:
    status, start, end, sec = step_info(name)
    width = min(100, max(1.5, 100 * sec / total_sec)) if sec is not None and total_sec else 0
    rows.append(
        f"<tr><td><div class='step'>{icon(ico, color)} {title}</div></td><td>{description}</td>"
        f"<td>{badge(label(status), tone(status))}</td><td>{duration(sec)}</td>"
        f"<td style='width:28%'><div class='track'><div class='fill' style='width:{width:.1f}%'></div></div></td>"
        f"<td>{clock(start)}</td><td>{clock(end)}</td></tr>")

st.markdown(
    f"<div class='card tl'><div class='title'>{icon('layers', size=28)} Execution Timeline</div>"
    "<table><thead><tr><th>Step</th><th>Description</th><th>Status</th><th>Duration</th>"
    f"<th>Timeline (total: {duration(total_sec)})</th><th>Start</th><th>End</th></tr></thead>"
    f"<tbody>{''.join(rows)}</tbody></table></div>",
    unsafe_allow_html=True)


# ───────────────────────────── Details ─────────────────────────────
if st.button("Refresh overview"):
    st.cache_data.clear()
    st.rerun()

with st.expander("Detailed logs"):
    left, right = st.columns(2)
    with left:
        st.markdown("#### Orchestration events")
        if events.empty:
            st.caption("No orchestration events for this run.")
        else:
            st.dataframe(events, width="stretch", hide_index=True, height=250)
    with right:
        st.markdown("#### Bronze ingestion details")
        d = safe("""SELECT EVENT_NUMBER,EVENT_NAME,EVENT_STATUS,EVENT_AT,DETAILS
         FROM EV_CARS.RAW.BRONZE_PIPELINE_EVENT_LOG WHERE RUN_ID=? ORDER BY EVENT_NUMBER""",
                 (bid,) if bid else ("",))
        if d.empty:
            st.caption("No Bronze events for this run.")
        else:
            st.dataframe(d, width="stretch", hide_index=True, height=250)

st.caption("Refresh clears the app cache only; it does not run the pipeline or refresh Dynamic Tables.")