"""Run every query in sql/analysis/, export one CSV per query, draw the SQL charts
and write the headline numbers to reports/results.json (section "sql").

Usage (from the repository root, after scripts/build_db.py):
    python scripts/run_analysis.py
"""
import os
import sys
from pathlib import Path

import matplotlib.dates as mdates
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "src"))
os.chdir(ROOT)

from bikes import db, results  # noqa: E402
from bikes import plotting as P  # noqa: E402
from bikes.config import DB_PATH, FIG_DIR, RESULTS, SOURCE_NOTE, TAB_DIR  # noqa: E402

P.set_style()
DAY_COLORS = {"workday": P.BLUE, "weekend": P.ORANGE, "holiday": P.AQUA}


def run_queries(con) -> dict[str, pd.DataFrame]:
    TAB_DIR.mkdir(parents=True, exist_ok=True)
    out = {}
    for f in db.analysis_files():
        df = db.run_file(con, f)
        df.to_csv(TAB_DIR / f"{f.stem}.csv", index=False)
        out[f.stem[:3]] = df
        print(f"  {f.name:<38} {len(df):>5} rows")
    return out


def fig_headline(con, q06: pd.DataFrame) -> None:
    d = con.execute("SELECT hire_date, hires FROM core.hire_day ORDER BY hire_date").df()
    d["hire_date"] = pd.to_datetime(d.hire_date)
    trend = d.set_index("hire_date").hires.rolling("28D", center=True, min_periods=14).median()
    fig, ax = plt.subplots(figsize=(11.5, 5))
    ax.scatter(d.hire_date, d.hires / 1000, s=7, color=P.BLUE, alpha=0.55, linewidth=0)
    ax.plot(trend.index, trend / 1000, color=P.TEXT, lw=1.6, label="28-day rolling median")
    labels = {
        "2015-07-09": ("Tube strike\n9 Jul 2015", (25, -8)),
        "2015-08-06": ("Tube strike\n6 Aug 2015", (25, -22)),
        "2016-12-25": ("Christmas Day:\nno Tube or buses", (-60, 70)),
    }
    for date, (text, off) in labels.items():
        r = d[d.hire_date == date].iloc[0]
        ax.scatter(r.hire_date, r.hires / 1000, s=40, color=P.ORANGE, zorder=4, edgecolor="white", linewidth=1)
        ax.annotate(text, (r.hire_date, r.hires / 1000), xytext=off, textcoords="offset points", fontsize=9,
                    arrowprops=dict(arrowstyle="-", color=P.TEXT_2, lw=0.8))
    ax.xaxis.set_major_locator(mdates.MonthLocator(bymonth=(1, 4, 7, 10)))
    ax.xaxis.set_major_formatter(mdates.DateFormatter("%b %Y"))
    ax.set_ylabel("Hires per day (thousands)")
    ax.set_ylim(0, 80)
    ax.legend(loc="upper left")
    P.finish(fig, "London's bike hires: a seasonal rhythm, broken by strikes and Christmas",
             "Santander Cycles hires per complete day, Jan 2015 to Jan 2017; each dot is one day", SOURCE_NOTE)
    P.save(fig, FIG_DIR / "fig01_headline_daily_hires.png")


def fig_daily_rhythm(q02: pd.DataFrame) -> None:
    fig, ax = plt.subplots(figsize=(10, 4.8))
    for col in ["workday", "weekend", "holiday"]:
        ax.plot(q02.hour, q02[col], color=DAY_COLORS[col], lw=2.2, label=col.capitalize() if col != "holiday" else "Bank holiday")
    ax.annotate("8am commute peak", (8, q02.workday[8]), xytext=(10.5, q02.workday[8] - 200), fontsize=9,
                arrowprops=dict(arrowstyle="-", color=P.TEXT_2, lw=0.8))
    ax.annotate("5–6pm return", (17, q02.workday[17]), xytext=(19.5, q02.workday[17] + 250), fontsize=9,
                arrowprops=dict(arrowstyle="-", color=P.TEXT_2, lw=0.8))
    ax.set_xticks(range(0, 24, 2), [f"{h:02d}:00" for h in range(0, 24, 2)])
    ax.set_ylabel("Average hires in the hour")
    ax.legend(loc="upper left")
    P.finish(fig, "Two commuter peaks on workdays, one leisure hump at weekends",
             "Average hires by hour of the day; bank holidays look like a quieter Sunday", SOURCE_NOTE)
    P.save(fig, FIG_DIR / "fig02_daily_rhythm.png")


def fig_heatmap(con) -> None:
    d = con.execute("""
        SELECT iso_weekday, dayname(ts) AS weekday, hour, avg(hires) AS h
        FROM mart.hour_features WHERE day_type <> 'holiday'
        GROUP BY ALL ORDER BY iso_weekday, hour""").df()
    m = d.pivot(index="iso_weekday", columns="hour", values="h")
    names = d.drop_duplicates("iso_weekday").set_index("iso_weekday").weekday
    fig, ax = plt.subplots(figsize=(11, 3.9))
    cmap = plt.matplotlib.colors.LinearSegmentedColormap.from_list("seq", P.SEQ_BLUE)
    im = ax.imshow(m.values, aspect="auto", cmap=cmap, vmin=0)
    ax.set_yticks(range(7), [names[i][:3] for i in m.index])
    ax.set_xticks(range(0, 24, 2), [f"{h:02d}" for h in range(0, 24, 2)])
    ax.set_xlabel("Hour of the day")
    ax.grid(False)
    for (i, j), v in np.ndenumerate(m.values):
        if v > 2500:
            ax.text(j, i, f"{v / 1000:.1f}k", ha="center", va="center", fontsize=7.5, color="white")
    cb = fig.colorbar(im, ax=ax, fraction=0.025, pad=0.01)
    cb.set_label("Average hires", color=P.TEXT_2)
    cb.outline.set_visible(False)
    P.finish(fig, "Hour-of-week profile: the strongest single predictor of demand",
             "Average hires per hour, bank holidays excluded", SOURCE_NOTE)
    P.save(fig, FIG_DIR / "fig03_hour_of_week_heatmap.png")


def fig_weather(q04: pd.DataFrame) -> None:
    d = q04[q04.weather != "Clear"].iloc[::-1].reset_index(drop=True)
    fig, ax = plt.subplots(figsize=(10, 4.6))
    y = np.arange(len(d))
    ax.hlines(y, d.naive_change_pct, d.matched_change_pct, color=P.NEUTRAL, lw=2)
    ax.scatter(d.naive_change_pct, y, s=60, color=P.NEUTRAL, zorder=3, label="Naive: all hours compared",
               edgecolor="white", linewidth=1)
    ax.scatter(d.matched_change_pct, y, s=60, color=P.BLUE, zorder=3,
               label="Matched: same hour of week, month and year", edgecolor="white", linewidth=1)
    for yi, r in d.iterrows():
        ax.text(max(r.matched_change_pct, r.naive_change_pct) + 3, yi, f"{r.matched_change_pct:+.0f}%  (n = {r.n_hours_matched:,.0f} h)",
                va="center", fontsize=9, color=P.TEXT_2)
    ax.axvline(0, color=P.TEXT_2, lw=1)
    ax.set_yticks(y, d.weather)
    ax.set_xlim(-95, 60)
    ax.grid(axis="y", visible=False)
    ax.set_xlabel("Hires vs. a clear-sky hour (%)")
    ax.legend(loc="upper left", fontsize=8.5)
    rain = d.set_index("weather").loc["Rain / light rain"]
    P.finish(fig, f"Rainy hours: about {abs(rain.matched_change_pct):.0f}% fewer hires than comparable clear hours, "
                  f"not the {abs(rain.naive_change_pct):.0f}% of a raw average",
             "Associations, not causal effects. Rain falls more often at night and in winter; matching removes that",
             SOURCE_NOTE)
    P.save(fig, FIG_DIR / "fig04_weather_matched.png")


def fig_temperature(q05: pd.DataFrame) -> None:
    fig, ax = plt.subplots(figsize=(10, 5))
    colors = {"Weekend 12-4pm": P.ORANGE, "Workday 5pm": P.AQUA, "Workday 8am": P.BLUE}
    for slot, g in q05.groupby("slot"):
        ax.plot(g.feels_like_band_c + 1, g.index_vs_8c, color=colors[slot], lw=2.2, marker="o", ms=4)
        last = g.iloc[-1]
        ax.text(last.feels_like_band_c + 1.6, last.index_vs_8c, slot, va="center", fontsize=9.5)
    ax.axhline(100, color=P.TEXT_2, lw=0.8, ls="--")
    ax.set_xlabel("Feels-like temperature (°C, 2-degree bands; dry hours only)")
    ax.set_ylabel("Hires, index (8–10 °C = 100)")
    ax.set_xlim(-2, 34)
    P.finish(fig, "Leisure riders follow the thermometer; commuters ride anyway",
             "Weekend-afternoon demand doubles from 8 °C to 26 °C; the workday 8am peak rises by about a tenth", SOURCE_NOTE)
    P.save(fig, FIG_DIR / "fig05_temperature_response.png")


def fig_yoy(q07: pd.DataFrame) -> None:
    d = q07.dropna(subset=["yoy_change_pct"]).copy()
    d["month"] = pd.to_datetime(d.month)
    d = d[d.month.dt.year == 2016]          # Jan 2017 holds only three days
    fig, ax = plt.subplots(figsize=(10, 4.4))
    colors = np.where(d.yoy_change_pct >= 0, P.BLUE, P.ORANGE)
    bars = ax.bar(d.month.dt.strftime("%b"), d.yoy_change_pct, color=colors, width=0.7)
    for b, gap in zip(bars, d.comparison_has_gaps):
        if gap:                         # either month misses >= 2% of its hours: read with care
            b.set_hatch("////")
            b.set_edgecolor("white")
    for i, r in enumerate(d.itertuples()):
        ax.text(i, r.yoy_change_pct + (0.8 if r.yoy_change_pct >= 0 else -0.8),
                f"{r.yoy_change_pct:+.1f}%" + ("*" if r.comparison_has_gaps else ""),
                ha="center", va="bottom" if r.yoy_change_pct >= 0 else "top", fontsize=8.5)
        ax.text(i, -14.5, f"{r.yoy_wet_share_change_pp:+.0f}", ha="center", fontsize=8, color=P.TEXT_2)
    ax.text(len(d) - 0.45, -14.5, "← change in rainy-hour share (pp)", ha="left", va="bottom", fontsize=8, color=P.TEXT_2)
    ax.axhline(0, color=P.TEXT_2, lw=0.8)
    ax.set_ylim(-17, 21)
    ax.set_yticks(range(-10, 21, 5))
    ax.set_xlim(-0.6, len(d) + 2.6)
    ax.grid(axis="x", visible=False)
    ax.set_ylabel("Change vs. same month 2015 (%)")
    P.finish(fig, "Growth in 2016 tracked the weather: wetter months fell, drier months grew",
             "Change in average hires per observed hour; grey numbers = change in share of rainy hours; "
             "hatched * = a month misses at least 2% of its hours",
             SOURCE_NOTE)
    P.save(fig, FIG_DIR / "fig06_year_on_year.png")


def headline_numbers(con, q: dict) -> dict:
    dq = db.dq_results(con)
    q01, q02, q03, q04, q05, q06, q07, q08, q09 = (q[k] for k in
                                                    ["q01", "q02", "q03", "q04", "q05", "q06", "q07", "q08", "q09"])
    allwd = q03[q03.weekday == "All workdays"].iloc[0]
    rain = q04.set_index("weather").loc["Rain / light rain"]
    snow = q04.set_index("weather").loc["Snowfall"]
    cloudy = q04.set_index("weather").loc["Cloudy"]
    t = q05.set_index(["slot", "feels_like_band_c"]).index_vs_8c
    strike1 = q06[q06.hire_date.astype(str) == "2015-07-09"].iloc[0]
    strike2 = q06[q06.hire_date.astype(str) == "2015-08-06"].iloc[0]
    xmas = q06[q06.hire_date.astype(str) == "2016-12-25"].iloc[0]
    d = con.execute("SELECT NULL, "
                    "avg(hires) FILTER (WHERE day_type = 'workday') AS wd, "
                    "avg(hires) FILTER (WHERE day_type = 'weekend') AS we, "
                    "avg(hires) FILTER (WHERE day_type = 'holiday') AS hol FROM core.hire_day").fetchone()
    per_hour = con.execute("SELECT avg(hires) FILTER (WHERE year = 2016) / avg(hires) FILTER (WHERE year = 2015) - 1 "
                           "FROM mart.hour_features").fetchone()[0]
    sunday = q08[q08.compared_with == "Sunday"].iloc[0]
    wd_peak = q09[(q09.day_type == "workday") & (q09.hour_band == "peaks 7-9, 16-19")].iloc[0]
    return {
        "source_rows": int(con.execute("SELECT count(*) FROM staging.london_merged").fetchone()[0]),
        "hours_in_period": int(con.execute("SELECT count(*) FROM core.hour_spine").fetchone()[0]),
        "incomplete_days": int(con.execute(
            "SELECT count(*) FROM (SELECT CAST(ts AS DATE) FROM core.hour_spine GROUP BY 1 "
            "HAVING count(*) FILTER (WHERE NOT is_missing) < 24)").fetchone()[0]),
        "missing_hours": int(q01.missing_hours.sum()),
        "n_gaps": int(len(q01)),
        "longest_gap_hours": int(q01.missing_hours.max()),
        "complete_days": int(con.execute("SELECT count(*) FROM core.hire_day").fetchone()[0]),
        "dq_checks_total": int(len(dq)),
        "dq_checks_error_level": int((dq.severity == "error").sum()),
        "workday_8am_avg": int(q02.workday[8]),
        "weekend_peak_hour": int(q02.weekend.idxmax()),
        "pct_workday_in_commute_peaks": float(allwd.pct_in_commute_peaks),
        "peak_to_midday_ratio": float(allwd.peak_to_midday_ratio),
        "friday_peak_to_midday": float(q03[q03.weekday == "Friday"].iloc[0].peak_to_midday_ratio),
        "avg_day_workday": int(round(d[1])), "avg_day_weekend": int(round(d[2])), "avg_day_holiday": int(round(d[3])),
        "rain_matched_pct": float(rain.matched_change_pct),
        "rain_naive_pct": float(rain.naive_change_pct),
        "rain_hours": int(rain.n_hours_total),
        "snow_matched_pct": float(snow.matched_change_pct),
        "cloudy_naive_pct": float(cloudy.naive_change_pct),
        "cloudy_matched_pct": float(cloudy.matched_change_pct),
        "weekend_index_26c": float(t[("Weekend 12-4pm", 26.0)]),
        "weekend_index_0c": float(t[("Weekend 12-4pm", 0.0)]),
        "workday8_index_16c": float(t[("Workday 8am", 16.0)]),
        "workday8_index_0c": float(t[("Workday 8am", 0.0)]),
        "strike1_hires": int(strike1.hires), "strike1_pct": float(strike1.pct_vs_expected),
        "strike2_hires": int(strike2.hires), "strike2_pct": float(strike2.pct_vs_expected),
        "xmas2016_hires": int(xmas.hires), "xmas2016_pct": float(xmas.pct_vs_expected),
        "tfl_strike1_official": 73094, "tfl_strike2_official": 63963,
        "strike1_vs_tfl_pct": round(100 * (strike1.hires / 73094 - 1), 1),
        "strike2_vs_tfl_pct": round(100 * (strike2.hires / 63963 - 1), 1),
        "yoy_per_hour_pct": round(100 * per_hour, 1),
        "yoy_best_month": str(q07.loc[q07.yoy_change_pct.idxmax(), "month"])[:7],
        "yoy_months_up": int((q07[pd.to_datetime(q07.month).dt.year == 2016].yoy_change_pct > 0).sum()),
        "yoy_best_pct": float(q07.yoy_change_pct.max()),
        "holiday_sunday_corr": float(sunday.profile_correlation),
        "holiday_vs_sunday_total_pct": round(100 * (sunday.bank_holiday_total / sunday.day_total - 1), 1),
        "workday_peak_p90": int(wd_peak.p90),
        "workday_peak_p99": int(wd_peak.p99),
        "max_hour_hires": int(q09.max_hires.max()),
    }


def main() -> None:
    con = db.connect(DB_PATH, read_only=True)
    print("Running analysis queries")
    q = run_queries(con)
    print("Drawing charts")
    fig_headline(con, q["q06"])
    fig_daily_rhythm(q["q02"])
    fig_heatmap(con)
    fig_weather(q["q04"])
    fig_temperature(q["q05"])
    fig_yoy(q["q07"])
    nums = headline_numbers(con, q)
    results.update(RESULTS, "sql", nums)
    for k, v in nums.items():
        print(f"  {k:<34} {v}")


if __name__ == "__main__":
    main()
