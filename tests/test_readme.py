"""Every headline number in the README must match reports/results.json."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
README = (ROOT / "README.md").read_text(encoding="utf-8").replace("\u2212", "-")  # typographic minus
R = json.loads((ROOT / "reports" / "results.json").read_text())
S, P = R["sql"], R["python"]


def present(text: str) -> None:
    assert text in README, f"README does not contain: {text!r}"


def test_sql_numbers_in_readme():
    present(f"**{S['pct_workday_in_commute_peaks']}%**")
    present(f"{S['peak_to_midday_ratio']}× the midday level")
    present(f"**{S['rain_matched_pct']}%** (matched SQL comparison)")
    present(f"| {S['rain_naive_pct']}%: part of it is confounding")
    present(f"**{S['strike1_hires']:,} and {S['strike2_hires']:,} hires**, {S['strike1_pct']}% and {S['strike2_pct']}% above")
    present(f"**{S['xmas2016_hires']:,} hires**, {S['xmas2016_pct']}% above")
    present(f"{S['workday_8am_avg']:,} hires on average at 8am")
    present(f"peaking at {S['weekend_peak_hour']}:00")
    present(f"profile correlation {S['holiday_sunday_corr']}")
    present(f"(correlation {S['holiday_sunday_corr']}), about {abs(S['holiday_vs_sunday_total_pct'])}% less volume")
    present(f"cloudy hours have {abs(S['cloudy_naive_pct'])}% fewer hires")
    present(f"the difference disappears (+{S['cloudy_matched_pct']}%)")
    present(f"index of {S['weekend_index_0c']:.0f} at 0–2 °C to {S['weekend_index_26c']:.0f} at 26–28 °C")
    present(f"from {S['workday8_index_0c']:.0f} to {S['workday8_index_16c']:.0f}")
    present(f"within {abs(S['strike1_vs_tfl_pct'])}%")
    present(f"{S['missing_hours']} hours (0.74%) are missing in {S['n_gaps']} gaps, the longest {S['longest_gap_hours']} hours")
    present(f"{S['complete_days']} days with all 24 hours")
    present(f"{S['incomplete_days']} days with fewer than 24 hours")
    present(f"{S['dq_checks_total']} checks; the {S['dq_checks_error_level']} error-level checks")
    present(f"The 90th-percentile peak hour has {S['workday_peak_p90']:,} hires and the 99th {S['workday_peak_p99']:,}")
    assert (S["strike1_vs_tfl_pct"], S["strike2_vs_tfl_pct"]) == (-0.8, -0.8)


def test_python_numbers_in_readme():
    present(f"**{P['glm_rain_pct']}%** (Poisson regression, 95% CI {P['glm_rain_ci_low']} to {P['glm_rain_ci_high']})")
    present(f"| Rain / light rain vs. clear | {P['glm_rain_pct']}% | {P['glm_rain_ci_low']}% to {P['glm_rain_ci_high']}% |")
    present(f"| Cloudy vs. clear | {P['glm_cloudy_pct']}% | not significant |")
    present(f"+{P['glm_temp_workday_pct']}% / +{P['glm_temp_weekend_pct']}% / +{P['glm_temp_holiday_pct']}%")
    present(f"| +10 points humidity | {P['glm_humidity_pct']}% |")
    present(f"| +10 km/h wind | {P['glm_wind_pct']}% |")
    present(f"Deviance explained: {P['glm_deviance_explained_pct']}%")
    present(f"with {P['glm_how_effects']} time-of-week effects")
    present(f"**WAPE {P['test_wape_best']}%** vs {P['test_wape_naive']}% for")
    present(f"({P['error_reduction_vs_naive_pct']}% lower error); in workday peaks {P['test_peak_wape_best']}% vs {P['test_peak_wape_naive']}%")
    present(f"covers **{P['calibrated_interval_coverage_pct']}%** of test hours, **{P['calibrated_peak_coverage_pct']}% in workday peaks** "
            f"(raw quantile model: {P['raw_interval_coverage_pct']}%)")
    present(f"{P['calibrated_interval_coverage_pct']}% coverage for a nominal 80%, {P['calibrated_peak_coverage_pct']}% in workday peaks "
            f"and {P['normalised_night_coverage_pct']}% at night")
    present(f"only {P['additive_peak_coverage_pct']}% in peaks and {P['additive_night_coverage_pct']}% at night")
    present(f"| **{P['best_model']} (chosen by cross-validation)** | **{P['test_wape_best']}%** | {P['test_peak_wape_best']}% |")
    present(f"| LightGBM: calendar + weather + lags | {P['test_wape_all']}% | {P['test_peak_wape_all']}% |")
    present(f"| LightGBM: calendar + lags (no weather) | {P['test_wape_no_weather']}% |")
    present(f"| Seasonal naive: same hour last week | {P['test_wape_naive']}% | {P['test_peak_wape_naive']}% |")
    present(f"the WAPE rises from {P['test_wape_best']}% to {P['stress_wape']}%")
    present(f"| WAPE {P['stress_wape']}% |")
    present(f"({P['test_wape_all']}% overall, {P['test_peak_wape_all']}% in peaks)")
