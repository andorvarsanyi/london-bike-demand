"""Integration tests on the full database built from the real file."""
from bikes import db


def test_all_error_level_checks_pass(con):
    failed = con.execute("SELECT check_name, n_failing, detail FROM dq.check_results "
                         "WHERE severity = 'error' AND NOT passed").fetchall()
    assert failed == [], failed


def test_hire_totals_preserved(con):
    raw = con.execute("SELECT sum(cnt) FROM staging.london_merged").fetchone()[0]
    clean = con.execute("SELECT sum(hires) FROM core.hire_hour").fetchone()[0]
    assert raw == clean


def test_strike_days_match_tfl_within_one_percent(con):
    # TfL press release, 15 March 2021: 73,094 (9 Jul 2015) and 63,963 (6 Aug 2015)
    got = dict(con.execute("SELECT CAST(hire_date AS VARCHAR), hires FROM core.hire_day "
                           "WHERE hire_date IN ('2015-07-09', '2015-08-06')").fetchall())
    assert abs(got["2015-07-09"] / 73094 - 1) < 0.01
    assert abs(got["2015-08-06"] / 63963 - 1) < 0.01


def test_every_analysis_query_runs(con):
    for f in db.analysis_files():
        df = db.run_file(con, f)
        assert df is not None and len(df) > 0, f.name
