# What Moves London's Bike Hires?

**Commuting, weather, Tube strikes and a day-ahead demand forecast for Santander Cycles, in SQL (DuckDB) and Python**

Andor Varsanyi · MSc Banking and Finance · ZHAW School of Management and Law

🌐 [See all my projects on my portfolio website](https://andorvarsanyi.github.io)

**📊 [Open the interactive Tableau dashboard](https://public.tableau.com/app/profile/andor.varsanyi5689/viz/LondonBikeRides_17283996974890/Dashboard)** to explore the data behind this project.

[![Tableau dashboard](reports/dashboard/tableau_dashboard.png)](https://public.tableau.com/app/profile/andor.varsanyi5689/viz/LondonBikeRides_17283996974890/Dashboard)

<sub>Click the picture to open the live dashboard.</sub>

SQL (window functions, gaps-and-islands, GROUPING SETS) · data modelling and data-quality testing · Python (pandas, statsmodels, LightGBM) · regression and time-series forecasting · pytest and GitHub Actions

![Python](https://img.shields.io/badge/Python-3.13-blue) ![DuckDB](https://img.shields.io/badge/DuckDB-SQL-yellow) ![LightGBM](https://img.shields.io/badge/LightGBM-forecast-green) ![statsmodels](https://img.shields.io/badge/statsmodels-Poisson%20GLM-orange) ![Tests](https://img.shields.io/badge/tests-pytest-brightgreen) [![Tableau dashboard](https://img.shields.io/badge/Tableau-Interactive%20dashboard-E97627?logo=tableau&logoColor=white)](https://public.tableau.com/app/profile/andor.varsanyi5689/viz/LondonBikeRides_17283996974890/Dashboard)

### Quick access

- 🗄 **SQL pipeline:** [`sql/`](sql/): staging → typed core model with dimension tables → hourly spine → [15 data-quality checks](sql/03_data_quality.sql)
- 🔎 **9 analysis queries:** [`sql/analysis/`](sql/analysis/), each with a header comment on the business question and the SQL technique
- 🐍 **Python notebook:** [`notebooks/bike_demand_drivers_and_forecast.ipynb`](notebooks/bike_demand_drivers_and_forecast.ipynb) *(executed, with all outputs)*
- 📊 **Results:** [`reports/tables/`](reports/tables/) · [`reports/figures/`](reports/figures/) (10 charts) · [`reports/results.json`](reports/results.json)
- ✅ **Tests:** [`tests/`](tests/): SQL run against a hand-built fixture, data quality, README numbers; in CI on every push
- 🔁 **Reproduce:** [a few commands](#reproduce), no database server needed

---

![Headline result](reports/figures/fig01_headline_daily_hires.png)

## The question

Santander Cycles is London's public bike-hire scheme. Its operators move bikes between docking stations all day so that riders find a bike in the morning and a free dock in the evening. That planning needs two things:

1. **Understanding:** what drives demand, hour by hour? How much do commuting, rain, temperature and special events matter, *like for like*?
2. **A forecast:** how many hires to expect tomorrow, hour by hour, with a range the operations team can plan against.

The data holds every hour from 4 January 2015 to 3 January 2017: 17,414 hourly counts of new hires, joined with weather. SQL does the modelling, data-quality checks and the descriptive analysis; Python does the regression, the forecast and its uncertainty.

## Key findings

| | Result |
|---|---|
| Share of workday hires in the two commuting peaks (7–9am, 4–7pm) | **61.8%**; at 8am demand is 3.43× the midday level |
| Hires in rainy vs. clear hours, same hour of the week and same month | **−29.8%** (matched SQL comparison); **−28.0%** (Poisson regression, 95% CI −30.4 to −25.6) |
| The same comparison as a raw average | −38.6%: part of it is confounding (rain is more common at night and in winter) |
| Tube strikes, 9 July and 6 August 2015 | **72,504 and 63,468 hires**, 87.4% and 84.8% above a normal day |
| Christmas Day 2016 (no Tube, buses or trains) | **36,653 hires**, 142.4% above a normal Sunday |
| Hourly forecast with **observed** weather as input, test period Sep 2016 – Jan 2017 | **WAPE 15.2%** vs 21.9% for "same hour last week" (31% lower error); in workday peaks 14.8% vs 14.6%: **no better** |
| The same forecast with simulated weather-forecast errors | WAPE 16.9% |
| 80% uncertainty band after rolling conformal calibration | covers **78.4%** of test hours, **69.2% in workday peaks** (raw quantile model: 58.4%) |

1. **It is a commuter system on workdays and a leisure system at weekends.** Workdays have two sharp peaks: 3,977 hires on average at 8am and a second, wider peak at 5–6pm. Weekends have one broad afternoon hump peaking at 15:00. A bank holiday follows a Sunday's shape almost exactly (profile correlation 0.994) at 19.5% lower volume, so Sundays are the right template for planning holidays.
2. **Rainy hours have about 30% fewer hires than comparable clear hours; cloud shows no detectable association.** A raw average says cloudy hours have 45.5% fewer hires. Compared like for like (same hour of the week, same month), the difference disappears (+1.8%): cloudy hours simply fall more often at night and in winter. Two methods, a stratified comparison in SQL and a Poisson regression with fixed effects in Python, agree on rain within two percentage points. These are associations after controlling for time patterns, not proven causal effects.
3. **Commuters ride anyway; leisure riders follow the thermometer.** In dry weather, weekend-afternoon demand rises from an index of 68 at 0–2 °C to 200 at 26–28 °C. The workday 8am peak moves only from 87 to 111. In the regression, one degree warmer goes with +1.2% hires on a workday, +3.4% at weekends and +4.5% on bank holidays.
4. **The biggest days were caused by the transport network, not the weather.** The three most unusual days in two years were Christmas Day 2016, when no other TfL transport runs, and the two Tube strikes. The strike-day totals match TfL's published figures (73,094 and 63,963) within 0.8%.
5. **A gradient-boosting forecast cuts the error by about a third, but not where it matters most.** With observed weather as input (an upper bound, since real forecasts are less accurate), the error falls from 21.9% to 15.2%; with simulated forecast errors it is 16.9%. In the workday commuter peaks the chosen model is no better than "same hour last week". The cross-validated choice used calendar and weather only; on the test period a version with recent demand would have done better (14.0% overall, 11.3% in peaks), because demand grew in autumn 2016. The choice is reported as made, not the one that looks best in hindsight.

## What this means for operations

* **Plan bank holidays from Sundays:** same hourly shape (correlation 0.994), about 19.5% less volume.
* **Staff and rebalance around the two workday peaks:** 61.8% of workday hires fall in 7–9am and 4–7pm. The 90th-percentile peak hour has 4,223 hires and the 99th 4,991, a sizing figure for peak capacity.
* **Use the weather forecast mainly for weekends and leisure hours.** That is where weather moves demand most; commuter demand barely reacts to temperature.
* **Keep an event calendar.** Tube strikes (+85% in a day) and Christmas Day (+142%) are the largest deviations in two years and cannot be predicted from weather or the calendar alone.
* **For the forecast, keep recent demand as an input** (or retrain monthly) so the model follows growth, and treat its uncertainty band as too narrow in the peaks (69% coverage for a nominal 80%).

<table>
<tr>
<td><img src="reports/figures/fig02_daily_rhythm.png" width="100%"><br><sub>Average hires by hour: workday, weekend, bank holiday</sub></td>
<td><img src="reports/figures/fig03_hour_of_week_heatmap.png" width="100%"><br><sub>Hour-of-week profile</sub></td>
</tr>
<tr>
<td><img src="reports/figures/fig04_weather_matched.png" width="100%"><br><sub>Weather associations: naive vs. matched comparison (SQL)</sub></td>
<td><img src="reports/figures/fig07_glm_effects.png" width="100%"><br><sub>Weather and temperature associations from the Poisson regression (Python)</sub></td>
</tr>
<tr>
<td><img src="reports/figures/fig05_temperature_response.png" width="100%"><br><sub>Temperature response: commuters vs. leisure riders</sub></td>
<td><img src="reports/figures/fig06_year_on_year.png" width="100%"><br><sub>2016 vs. 2015 by month, with the change in rainy hours</sub></td>
</tr>
<tr>
<td><img src="reports/figures/fig08_model_comparison.png" width="100%"><br><sub>Forecast error on the test period, five models</sub></td>
<td><img src="reports/figures/fig09_forecast_vs_actual.png" width="100%"><br><sub>Two test weeks: forecast, actual and the calibrated 80% band</sub></td>
</tr>
</table>

## Data model

```mermaid
flowchart LR
    A[london_merged.csv<br/>17,414 hours] --> B[staging.london_merged]
    B --> C[core.hire_hour<br/>typed, renamed, CHECK constraints]
    W[core.weather_code<br/>decoded codes] --> C
    H[core.bank_holiday<br/>official list] -.verifies.-> C
    C --> S[core.hour_spine<br/>all 17,544 hours, 130 missing]
    C --> D[core.hire_day<br/>696 complete days]
    C --> F[mart.hour_features<br/>lags joined by timestamp]
    E[core.calendar_event<br/>strikes, Christmas] -.labels.-> Q
    S & D & F --> Q[sql/analysis q01-q09]
    F --> P[Python notebook<br/>GLM, forecast, intervals]
```

| Object | Grain | Notes |
|---|---|---|
| `core.hire_hour` | hour | `PRIMARY KEY (ts)`; CHECKs on hires ≥ 0, plausible temperature, humidity 0–100; FK to `core.weather_code` |
| `core.weather_code` | code | 8 documented codes decoded explicitly (an unknown code fails a check, never becomes NULL) |
| `core.bank_holiday` | date | the 17 England & Wales bank holidays, 2015–2017, used to verify the source's holiday flag |
| `core.hour_spine` | hour | every hour between first and last observation, with `is_missing` |
| `core.hire_day` | day | daily totals for the 696 days with all 24 hours; day type, temperature, rainy daytime hours |
| `mart.hour_features` | hour | model-ready: hour of week, day type, weather, and lags of 24 h and 168 h joined **by timestamp** |
| `core.calendar_event` | date | Tube strikes, Christmas Days, a free-access weekend (from TfL press releases); used only to label results |

## How the analysis avoids common pitfalls

* **Missing hours are made visible, not ignored.** 130 hours (0.74%) are missing in 30 gaps, the longest 37 hours. A complete hourly spine exposes them; daily totals use only complete days; year-on-year growth uses hires *per observed hour*, not monthly sums.
* **Lags by timestamp, not by row.** `LAG(hires, 24)` would silently pull the wrong hour after a gap. Lags are joined on `ts - INTERVAL 24 HOUR`, and a check confirms a lag is filled only when that exact hour exists.
* **Flags verified, not trusted.** The weekend flag is checked against the calendar, the holiday flag against the official bank-holiday list, the season code against the month.
* **Like-for-like weather comparisons.** Raw averages confound weather with time of day and season. SQL compares hours within the same hour-of-week, month and year cell against clear-sky hours; Python uses fixed effects and the same clear-sky reference. Both give about −30% for rain.
* **No look-ahead in the forecast.** Features are those known at the end of the previous day. The model is chosen by rolling-origin cross-validation (six monthly folds), and the test period is used once.
* **Honest uncertainty.** The quantile model's nominal 80% band covered only 58.4% of test hours. Rolling conformal calibration, using only the 28 days already observed before each forecast and scaling each hour's correction to its own band width, brings it to 78.4% overall. Coverage is reported by hour band too: 69.2% in workday peaks, where it falls short.

## SQL highlights

**1. A "same weekday, surrounding six weeks" baseline with a RANGE window** ([q06](sql/analysis/q06_unusual_days.sql)). Each day is compared with the median of the same weekday within ±21 days, itself excluded:

```sql
median(hires) OVER (
    PARTITION BY weekday
    ORDER BY hire_date
    RANGE BETWEEN INTERVAL 21 DAYS PRECEDING AND INTERVAL 21 DAYS FOLLOWING
    EXCLUDE CURRENT ROW) AS expected_hires
```

**2. A matched comparison of weather effects** ([q04](sql/analysis/q04_weather_effect_matched.sql)). Hours are compared only with clear-sky hours from the same hour of the week, month and year, then averaged with weights:

```sql
WITH cells AS (
    SELECT year, month, hour_of_week, weather_code, count(*) AS n_hours, avg(hires) AS avg_hires
    FROM mart.hour_features WHERE day_type <> 'holiday' GROUP BY ALL
),
baseline AS (
    SELECT year, month, hour_of_week, sum(avg_hires * n_hours) / sum(n_hours) AS base_hires
    FROM cells WHERE weather_code = 1 GROUP BY ALL
)
SELECT c.weather_code,
       sum(c.n_hours * c.avg_hires / b.base_hires) / sum(c.n_hours) AS matched_ratio
FROM cells c JOIN baseline b USING (year, month, hour_of_week)
...
```

**3. An hourly spine and gaps-and-islands** ([02_model.sql](sql/02_model.sql), [q01](sql/analysis/q01_coverage_and_gaps.sql)):

```sql
SELECT unnest(generate_series(min(ts), max(ts), INTERVAL 1 HOUR)) AS ts FROM core.hire_hour
...
row_number() OVER (ORDER BY ts)
  - row_number() OVER (PARTITION BY is_missing ORDER BY ts) AS grp      -- one id per run
```

**4. Lags joined by timestamp** ([02_model.sql](sql/02_model.sql)):

```sql
LEFT JOIN core.hire_hour d1 ON d1.ts = h.ts - INTERVAL 24 HOUR
LEFT JOIN core.hire_hour d7 ON d7.ts = h.ts - INTERVAL 168 HOUR
```

Also used: `GROUPING SETS` and `ROLLUP` subtotals, `percentile_cont ... WITHIN GROUP`, `corr()` between hourly profiles, `first_value` indexing, `LAG(…, 12)` for year-on-year change, `concat_ws` to build explanations, `QUALIFY` for top-N per group.

## The 9 analysis queries

| # | Business question | Main techniques |
|---|---|---|
| [q01](sql/analysis/q01_coverage_and_gaps.sql) | How complete is the hourly series? | hourly spine, gaps-and-islands |
| [q02](sql/analysis/q02_daily_rhythm.sql) | What does a day of hires look like? | conditional aggregation, share of day via window |
| [q03](sql/analysis/q03_commute_share.sql) | How much of the demand is commuting? | `FILTER`, `GROUPING SETS`, peak-to-midday ratio |
| [q04](sql/analysis/q04_weather_effect_matched.sql) | Weather effects, like for like | stratified (matched) comparison vs. naive ratio |
| [q05](sql/analysis/q05_temperature_response.sql) | Who reacts to temperature? | binning, `first_value` index |
| [q06](sql/analysis/q06_unusual_days.sql) | Which days broke the pattern, and why? | `RANGE` window with `INTERVAL`s, `EXCLUDE CURRENT ROW`, `QUALIFY`, event labels |
| [q07](sql/analysis/q07_year_on_year.sql) | Is the scheme growing? | `LAG(…, 12)`, per-observed-hour normalisation |
| [q08](sql/analysis/q08_holidays.sql) | Does a bank holiday behave like a Sunday? | `corr()` of hourly profiles |
| [q09](sql/analysis/q09_peak_load.sql) | How big are the busiest hours? | `percentile_cont`, `ROLLUP` |

## Python: explanation, forecast, uncertainty

**Poisson regression with fixed effects.** Hourly hires on weather, temperature (by day type), humidity and wind, with 192 time-of-week effects (168 hours of the week plus 24 bank-holiday hours, so no cell rests on a single observation) and 25 month effects; standard errors clustered by day (730 clusters), which also absorbs over-dispersion. Deviance explained: 95.6%.

| Effect (same hour of week, same month) | Change in hires | 95% CI |
|---|---|---|
| Rain / light rain vs. clear | −28.0% | −30.4% to −25.6% |
| Cloudy vs. clear | −1.0% | not significant |
| +1 °C, workday / weekend / bank holiday | +1.2% / +3.4% / +4.5% | |
| +10 points humidity | −6.8% | |
| +10 km/h wind | −3.6% | |

**Day-ahead forecast.** Five models scored once on the test period (Sep 2016 – Jan 2017) after model selection by six-fold rolling-origin cross-validation (Mar–Aug 2016):

| Model | Test WAPE | Workday-peak WAPE |
|---|---|---|
| Profile: training mean by day type and hour | 25.6% | 21.4% |
| Seasonal naive: same hour last week | 21.9% | 14.6% |
| LightGBM: calendar + lags (no weather) | 17.0% | 12.3% |
| **LightGBM: calendar + weather (chosen by cross-validation)** | **15.2%** | 14.8% |
| LightGBM: calendar + weather + lags | 14.0% | 11.3% |

The chosen model wins on leisure and off-peak hours but not in the commuter peaks, where demand grew in autumn 2016 and only lag features carry the new level. The notebook discusses this; a production version would keep the lags or retrain monthly.

**Uncertainty and stress test.** Quantile LightGBM (10th / 90th percentile) with rolling, width-normalised split-conformal calibration: 78.4% coverage for a nominal 80%, 69.2% in workday peaks and 78.6% at night. A simpler additive correction reaches similar overall coverage but only 50.9% in peaks and 94.8% at night, which is why the normalised version is used. Fed with simulated noisy weather (±2 °C, 20% of weather conditions wrong), the WAPE rises from 15.2% to 16.9%. This is a simulation, not a test against archived weather forecasts.

## Data quality

[`03_data_quality.sql`](sql/03_data_quality.sql) creates `dq.check_results` with 15 checks; the 10 error-level checks must pass or the build fails:

* every source row reaches the typed table; one row per timestamp; every timestamp on the hour
* every weather code decodes; weekend flag matches the calendar; holiday flag matches the official list; season matches the month
* feels-like temperature within 10 °C of air temperature
* observed + missing hours = every hour in the period; the 24 h and 168 h lags are filled only when that exact hour exists

Information-level findings: 130 missing hours in 30 gaps (longest: 37 hours from 1 September 2016, 23:00, so 2 September 2016 has no data at all); 35 days with fewer than 24 hours. Each of the 4 clock-change days has missing hours, but they do not follow one clean pattern: in spring 2015 the 02:00 hour is missing and the only zero-hire hour in the file is 01:00 that night; in spring 2016 ten hours (01:00–10:00) are missing; in both autumns 23:00 is missing, where a clean switch would duplicate 01:00 instead. This looks like an export quirk around daylight saving rather than clean local time, so those hours are treated as missing, not explained.

**External check:** the two Tube-strike days in this file (72,504 and 63,468 hires) are 0.8% below TfL's official totals (73,094 and 63,963). The dataset description says long-duration hires are not counted, which fits a small, consistent shortfall.

## Limitations

* **System-wide counts only.** Rebalancing happens per docking station; this data has no station dimension, so the forecast is an input to planning, not a station-level plan.
* **Observed weather stands in for forecast weather.** Section D of the notebook only simulates forecast errors; it is not validated against archived weather forecasts, and real errors are correlated across hours. The true day-ahead accuracy lies somewhere above the 15.2% observed-weather figure.
* **Two years, one scheme.** The weather effects describe London in 2015–2016; the scheme has since grown and added e-bikes.
* **The holiday and event analysis rests on few days** (16 bank holidays, 2 strikes, 2 Christmas Days).
* **Year-on-year growth** compares hires per observed hour; months with gaps of 2% or more (January and September 2016 comparisons, among others) are marked in the chart and should be read with care.

## Repository structure

```
london-bike-demand/
├── data/raw/london_merged.csv           # 17,414 hourly rows (1 MB)
├── data/README.md                       # source, checksums, data dictionary, known issues
├── sql/
│   ├── 01_staging.sql                   # raw landing table
│   ├── 02_model.sql                     # dimensions, typed fact table, hourly spine, daily table, mart
│   ├── 03_data_quality.sql              # 15 automated checks -> dq.check_results
│   └── analysis/q01..q09_*.sql          # the business questions
├── scripts/
│   ├── build_db.py                      # build data/bikes.duckdb from scratch (< 1 s)
│   └── run_analysis.py                  # run q01-q09 -> CSV tables, charts, results.json
├── notebooks/bike_demand_drivers_and_forecast.ipynb
├── src/bikes/                           # helpers: database access, chart style, results
├── reports/tables/  reports/figures/  reports/results.json
├── tests/                               # SQL unit tests on a fixture, data quality, README numbers
└── .github/workflows/ci.yml
```

## Reproduce

```bash
git clone https://github.com/andorvarsanyi/london-bike-demand.git
cd london-bike-demand
python -m venv .venv && source .venv/bin/activate      # Windows: .venv\Scripts\activate
pip install -r requirements.txt     # or requirements-lock.txt for the exact tested versions
python scripts/build_db.py          # staging -> core -> data-quality checks
python scripts/run_analysis.py      # 9 queries -> tables, charts, results.json
jupyter nbconvert --to notebook --execute --inplace notebooks/bike_demand_drivers_and_forecast.ipynb   # ~1 min
pytest -q                           # last: the README test reads results.json from both steps
```

The pipeline files `01`–`03` must run in order. After the build, every analysis query runs on its own in the DuckDB CLI or DBeaver from the repository root, e.g. `duckdb data/bikes.duckdb < sql/analysis/q04_weather_effect_matched.sql`.

## Data and references

* **Data:** H. Mavrodiev, *London bike sharing dataset*, Kaggle ([kaggle.com/datasets/hmavrodiev/london-bike-sharing-dataset](https://www.kaggle.com/datasets/hmavrodiev/london-bike-sharing-dataset)). Hire counts from Transport for London open data (Powered by TfL Open Data); weather from freemeteo.com; holidays from gov.uk. See [`data/README.md`](data/README.md).
* TfL press releases on the 2015 Tube strikes and Santander Cycles' busiest days (strike-day totals used for the external check).
* Romano, Y., Patterson, E., & Candès, E. (2019). Conformalized quantile regression. *Advances in Neural Information Processing Systems*, 32.
* Ke, G., Meng, Q., Finley, T., et al. (2017). LightGBM: A highly efficient gradient boosting decision tree. *Advances in Neural Information Processing Systems*, 30.
* Hyndman, R. J., & Athanasopoulos, G. (2021). *Forecasting: Principles and Practice* (3rd ed.). OTexts. Time-series cross-validation and forecast accuracy measures.
* Cameron, A. C., & Miller, D. L. (2015). A practitioner's guide to cluster-robust inference. *Journal of Human Resources*, 50(2), 317–372.

## Author

**Andor Varsanyi** · Banking and Finance MSc · School of Management and Law, ZHAW Zurich University of Applied Sciences

Code: MIT license. Data: see [`data/README.md`](data/README.md).
