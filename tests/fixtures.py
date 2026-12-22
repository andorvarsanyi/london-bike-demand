"""A tiny hand-built version of london_merged.csv with answers known in advance."""
from datetime import datetime, timedelta

import duckdb

START = datetime(2015, 5, 25)  # a Monday and a bank holiday


def _rows(days: int, hires_fn, weather_fn, skip=(), start: datetime = START):
    rows = []
    for h in range(24 * days):
        ts = start + timedelta(hours=h)
        if ts in skip:
            continue
        rows.append((ts, hires_fn(ts), 15.0, 14.0, 70.0, 10.0, float(weather_fn(ts)),
                     1.0 if ts.date() == START.date() else 0.0,   # 25 May 2015 is a bank holiday
                     1.0 if ts.isoweekday() >= 6 else 0.0, 0.0 if ts.month in (3, 4, 5) else 1.0))
    return rows


def build(rows) -> duckdb.DuckDBPyConnection:
    con = duckdb.connect()
    con.execute("CREATE SCHEMA staging")
    con.execute("""CREATE TABLE staging.london_merged ("timestamp" TIMESTAMP, cnt BIGINT, t1 DOUBLE, t2 DOUBLE,
                   hum DOUBLE, wind_speed DOUBLE, weather_code DOUBLE, is_holiday DOUBLE,
                   is_weekend DOUBLE, season DOUBLE)""")
    con.executemany("INSERT INTO staging.london_merged VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)", rows)
    return con


def gap_fixture() -> duckdb.DuckDBPyConnection:
    """8 days, hires = 100 + hour; one missing hour on 26 May at 10:00."""
    return build(_rows(8, lambda ts: 100 + ts.hour, lambda ts: 1, skip={datetime(2015, 5, 26, 10)}))


def weather_fixture() -> duckdb.DuckDBPyConnection:
    """14 days in June: week 1 clear with 200 hires every hour, week 2 rain with 140 (-30%)."""
    def week2(ts):
        return ts >= datetime(2015, 6, 8)
    return build(_rows(14, lambda ts: 140 if week2(ts) else 200, lambda ts: 7 if week2(ts) else 1,
                       start=datetime(2015, 6, 1)))
