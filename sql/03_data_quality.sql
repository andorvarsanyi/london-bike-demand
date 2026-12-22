/* =============================================================================
   03_data_quality.sql — automated data-quality checks -> dq.check_results
   severity 'error' must pass (CI fails otherwise); 'info' is reported only.
   ========================================================================== */

CREATE SCHEMA IF NOT EXISTS dq;

CREATE OR REPLACE VIEW dq.check_results AS
WITH
completeness AS (
    SELECT 'completeness: every source row reaches core.hire_hour' AS check_name, 'error' AS severity,
           abs((SELECT count(*) FROM staging.london_merged) - (SELECT count(*) FROM core.hire_hour)) AS n_failing,
           (SELECT count(*) FROM staging.london_merged)::VARCHAR || ' source rows' AS detail
),
unique_ts AS (
    SELECT 'grain: one row per timestamp' AS check_name, 'error' AS severity,
           count(*) - count(DISTINCT "timestamp") AS n_failing, '' AS detail
    FROM staging.london_merged
),
on_the_hour AS (
    SELECT 'grain: every timestamp is on the hour' AS check_name, 'error' AS severity,
           count(*) FILTER (WHERE minute(ts) <> 0 OR second(ts) <> 0) AS n_failing, '' AS detail
    FROM core.hire_hour
),
codes AS (
    SELECT 'decoding: every weather code is in core.weather_code' AS check_name, 'error' AS severity,
           count(*) AS n_failing,
           coalesce(string_agg(DISTINCT CAST(s.weather_code AS VARCHAR), ', '), '') AS detail
    FROM staging.london_merged s
    LEFT JOIN core.weather_code w ON w.weather_code = CAST(s.weather_code AS INTEGER)
    WHERE w.weather_code IS NULL
),
weekend AS (
    SELECT 'flags: is_weekend matches the calendar' AS check_name, 'error' AS severity,
           count(*) FILTER (WHERE is_weekend <> (isodow(ts) IN (6, 7))) AS n_failing, '' AS detail
    FROM core.hire_hour
),
holiday AS (
    SELECT 'flags: is_holiday matches the official bank-holiday list' AS check_name, 'error' AS severity,
           count(*) FILTER (WHERE h.is_holiday <> (b.holiday_date IS NOT NULL)) AS n_failing,
           format('{} holiday dates in the data', count(DISTINCT h.hire_date) FILTER (WHERE h.is_holiday)) AS detail
    FROM core.hire_hour h
    LEFT JOIN core.bank_holiday b ON b.holiday_date = h.hire_date
),
season AS (
    SELECT 'flags: season code matches the meteorological season of the month' AS check_name, 'error' AS severity,
           count(*) FILTER (WHERE season <> CASE WHEN month(ts) IN (3, 4, 5)  THEN 'spring'
                                                 WHEN month(ts) IN (6, 7, 8)  THEN 'summer'
                                                 WHEN month(ts) IN (9, 10, 11) THEN 'autumn'
                                                 ELSE 'winter' END) AS n_failing, '' AS detail
    FROM core.hire_hour
),
feels AS (
    SELECT 'plausibility: feels-like within 10 °C of air temperature' AS check_name, 'error' AS severity,
           count(*) FILTER (WHERE abs(feels_like_c - temp_c) > 10) AS n_failing,
           format('largest gap {:.1f} °C', max(abs(feels_like_c - temp_c))) AS detail
    FROM core.hire_hour
),
spine AS (
    SELECT 'spine: observed + missing hours = every hour in the period' AS check_name, 'error' AS severity,
           abs((SELECT count(*) FROM core.hour_spine WHERE NOT is_missing) - (SELECT count(*) FROM core.hire_hour)) AS n_failing,
           (SELECT count(*) FROM core.hour_spine)::VARCHAR || ' hours in the period' AS detail
),
lags AS (
    SELECT 'lags: the 24 h and 168 h lags are filled only when that exact hour exists' AS check_name,
           'error' AS severity,
           count(*) FILTER (WHERE (f.hires_lag_24h  IS NOT NULL) <> coalesce(NOT s1.is_missing, false))
         + count(*) FILTER (WHERE (f.hires_lag_168h IS NOT NULL) <> coalesce(NOT s7.is_missing, false)) AS n_failing,
           '' AS detail
    FROM mart.hour_features f
    LEFT JOIN core.hour_spine s1 ON s1.ts = f.ts - INTERVAL 24 HOUR
    LEFT JOIN core.hour_spine s7 ON s7.ts = f.ts - INTERVAL 168 HOUR
),
-- INFO -------------------------------------------------------------------------
missing AS (
    SELECT 'info: hours missing from the hourly series' AS check_name, 'info' AS severity,
           count(*) FILTER (WHERE is_missing) AS n_failing,
           format('{:.2f}% of {} hours', 100.0 * count(*) FILTER (WHERE is_missing) / count(*), count(*)) AS detail
    FROM core.hour_spine
),
gaps AS (
    SELECT 'info: gaps (runs of consecutive missing hours)' AS check_name, 'info' AS severity,
           count(*) AS n_failing,
           format('longest {} hours, from {}', max(len), arg_max(gap_start, len)) AS detail
    FROM (SELECT min(ts) AS gap_start, count(*) AS len
          FROM (SELECT ts, is_missing,
                       row_number() OVER (ORDER BY ts)
                     - row_number() OVER (PARTITION BY is_missing ORDER BY ts) AS grp
                FROM core.hour_spine)
          WHERE is_missing
          GROUP BY grp)
),
dst AS (
    SELECT 'info: missing hours on the four clock-change days' AS check_name, 'info' AS severity,
           count(*) AS n_failing,
           string_agg(strftime(ts, '%Y-%m-%d %H:00'), ', ' ORDER BY ts) AS detail
    FROM core.hour_spine
    WHERE is_missing AND CAST(ts AS DATE) IN ('2015-03-29', '2015-10-25', '2016-03-27', '2016-10-30')
),
incomplete_days AS (            -- counted on the spine, so a day with no rows at all is included
    SELECT 'info: days with fewer than 24 observed hours (excluded from core.hire_day)' AS check_name,
           'info' AS severity, count(*) AS n_failing,
           format('including {} day(s) with no observations at all: {}',
                  count(*) FILTER (WHERE observed = 0),
                  coalesce(string_agg(CAST(d AS VARCHAR), ', ') FILTER (WHERE observed = 0), '-')) AS detail
    FROM (SELECT CAST(ts AS DATE) AS d, count(*) FILTER (WHERE NOT is_missing) AS observed
          FROM core.hour_spine GROUP BY 1 HAVING count(*) FILTER (WHERE NOT is_missing) < 24)
),
zero AS (
    SELECT 'info: hours with zero hires' AS check_name, 'info' AS severity,
           count(*) FILTER (WHERE hires = 0) AS n_failing,
           coalesce(string_agg(CAST(ts AS VARCHAR), ', ') FILTER (WHERE hires = 0), '') AS detail
    FROM core.hire_hour
)
SELECT row_number() OVER () AS check_id, check_name, severity,
       CAST(n_failing AS BIGINT) AS n_failing,
       (severity = 'info' OR n_failing = 0) AS passed,
       detail
FROM (
    SELECT * FROM completeness UNION ALL SELECT * FROM unique_ts   UNION ALL
    SELECT * FROM on_the_hour  UNION ALL SELECT * FROM codes       UNION ALL
    SELECT * FROM weekend      UNION ALL SELECT * FROM holiday     UNION ALL
    SELECT * FROM season       UNION ALL SELECT * FROM feels       UNION ALL
    SELECT * FROM spine        UNION ALL SELECT * FROM lags        UNION ALL
    SELECT * FROM missing      UNION ALL SELECT * FROM gaps        UNION ALL
    SELECT * FROM dst          UNION ALL SELECT * FROM incomplete_days UNION ALL
    SELECT * FROM zero
);
