/* Q01 · How complete is the hourly series?
   ---------------------------------------------------------------------------
   Business question: can the series be used as-is for daily totals and lags?
   Technique:         complete hourly spine (generate_series), gaps-and-islands
                      to turn missing hours into gaps, FILTER aggregates.
   Finding:           130 hours (0.74%) are missing, in 30 gaps; the longest
                      lasts 37 hours. Daily totals therefore use complete days
                      only, and lags are joined by timestamp, never by row.
*/
WITH runs AS (
    SELECT ts, is_missing,
           row_number() OVER (ORDER BY ts)
         - row_number() OVER (PARTITION BY is_missing ORDER BY ts) AS grp
    FROM core.hour_spine
),
gaps AS (
    SELECT min(ts) AS gap_start, max(ts) AS gap_end, count(*) AS missing_hours
    FROM runs
    WHERE is_missing
    GROUP BY grp
)
SELECT
    gap_start,
    gap_end,
    missing_hours,
    dayname(gap_start)                                                AS weekday,
    CAST(gap_start AS DATE) IN ('2015-03-29', '2015-10-25',
                                '2016-03-27', '2016-10-30')           AS on_clock_change_day,
    rank() OVER (ORDER BY missing_hours DESC)                          AS size_rank,
    sum(missing_hours) OVER ()                                         AS total_missing_hours
FROM gaps
ORDER BY missing_hours DESC, gap_start;
