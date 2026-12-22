/* Q03 · How much of the demand is commuting?
   ---------------------------------------------------------------------------
   Business question: what share of workday hires falls in the two commuting
                      peaks, and how does each weekday compare?
   Technique:         CASE buckets, FILTER, ratio of peak to midday demand,
                      GROUPING SETS for an all-workdays total.
*/
WITH buckets AS (
    SELECT iso_weekday, dayname(ts) AS weekday, hire_date, hires,
           CASE WHEN hour BETWEEN 7 AND 9   THEN 'am_peak'
                WHEN hour BETWEEN 16 AND 19 THEN 'pm_peak'
                WHEN hour BETWEEN 10 AND 15 THEN 'midday'
                ELSE 'other' END AS bucket,
           hour
    FROM mart.hour_features
    WHERE day_type = 'workday'
)
SELECT
    CASE WHEN grouping(iso_weekday) = 1 THEN 'All workdays' ELSE any_value(weekday) END  AS weekday,
    count(DISTINCT hire_date)                                                           AS n_days,
    round(100.0 * sum(hires) FILTER (WHERE bucket IN ('am_peak', 'pm_peak')) / sum(hires), 1)
                                                                                         AS pct_in_commute_peaks,
    round(avg(hires) FILTER (WHERE hour = 8))                                            AS avg_hires_8am,
    round(avg(hires) FILTER (WHERE hour = 17))                                           AS avg_hires_5pm,
    round(avg(hires) FILTER (WHERE bucket = 'midday'))                                   AS avg_hires_midday,
    round(avg(hires) FILTER (WHERE hour = 8) / avg(hires) FILTER (WHERE bucket = 'midday'), 2)
                                                                                         AS peak_to_midday_ratio
FROM buckets
GROUP BY GROUPING SETS ((iso_weekday), ())
ORDER BY grouping(iso_weekday), min(iso_weekday);
