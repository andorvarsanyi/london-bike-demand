"""Unit tests: run the real SQL files against hand-built fixtures with known answers."""
from datetime import datetime

import pytest

from bikes import db
from bikes.db import SQL_DIR
from fixtures import gap_fixture, weather_fixture


@pytest.fixture()
def gaps():
    con = gap_fixture()
    db.run_file(con, SQL_DIR / "02_model.sql")
    db.run_file(con, SQL_DIR / "03_data_quality.sql")
    yield con
    con.close()


def test_spine_exposes_the_missing_hour(gaps):
    missing = gaps.execute("SELECT ts FROM core.hour_spine WHERE is_missing").fetchall()
    assert missing == [(datetime(2015, 5, 26, 10),)]


def test_incomplete_day_is_excluded_from_daily_table(gaps):
    days = [r[0].isoformat() for r in gaps.execute("SELECT hire_date FROM core.hire_day ORDER BY 1").fetchall()]
    assert "2015-05-26" not in days and len(days) == 7


def test_holiday_day_type(gaps):
    assert gaps.execute("SELECT day_type FROM core.hire_day WHERE hire_date = DATE '2015-05-25'").fetchone()[0] == "holiday"


def test_lags_are_joined_by_timestamp_not_row(gaps):
    lag24, lag168 = gaps.execute(
        "SELECT hires_lag_24h, hires_lag_168h FROM mart.hour_features WHERE ts = TIMESTAMP '2015-06-01 10:00'"
    ).fetchone()
    assert lag168 == 110            # 25 May 10:00 exists
    # 27 May 10:00 looks back 24 h to the missing 26 May 10:00: must be NULL, not the neighbouring row
    assert gaps.execute("SELECT hires_lag_24h FROM mart.hour_features "
                        "WHERE ts = TIMESTAMP '2015-05-27 10:00'").fetchone()[0] is None


def test_quality_checks_pass_on_fixture(gaps):
    failed = gaps.execute("SELECT check_name FROM dq.check_results WHERE NOT passed").fetchall()
    assert failed == []


def test_matched_weather_comparison_recovers_known_effect():
    con = weather_fixture()
    db.run_file(con, SQL_DIR / "02_model.sql")
    out = db.run_file(con, SQL_DIR / "analysis" / "q04_weather_effect_matched.sql").set_index("weather")
    assert out.loc["Rain / light rain", "matched_change_pct"] == pytest.approx(-30.0)


def test_fully_missing_day_counted_as_incomplete():
    """A day with no rows at all must still be reported (counted on the spine, not on observed rows)."""
    from fixtures import _rows, build
    skip = {datetime(2015, 5, 27, h) for h in range(24)}
    con = build(_rows(8, lambda ts: 100, lambda ts: 1, skip=skip))
    db.run_file(con, SQL_DIR / "02_model.sql")
    db.run_file(con, SQL_DIR / "03_data_quality.sql")
    n, detail = con.execute("SELECT n_failing, detail FROM dq.check_results "
                            "WHERE check_name LIKE 'info: days with fewer%'").fetchone()
    assert n == 1 and "2015-05-27" in detail
