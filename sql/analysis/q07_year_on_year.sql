/* Q07 · Is the scheme growing?
   ---------------------------------------------------------------------------
   Business question: month by month, did 2016 have more hires than 2015?
   Pitfall avoided:   months have different numbers of missing hours, so raw
                      monthly sums are not comparable. Each month is compared on
                      average hires per observed hour.
   Technique:         date_trunc, LAG over 12 months, partial-month flag.
*/
WITH monthly AS (
    SELECT date_trunc('month', ts)            AS month_start,
           count(*)                           AS hours_observed,
           sum(hires)                         AS hires,
           avg(hires)                         AS hires_per_hour,
           avg(temp_c)                        AS avg_temp_c,
           avg(is_wet::INT)                   AS wet_share
    FROM mart.hour_features
    GROUP BY 1
)
SELECT
    CAST(month_start AS DATE)                                                AS month,
    hours_observed,
    hires,
    round(hires_per_hour, 1)                                                 AS hires_per_hour,
    round(100.0 * (hires_per_hour / lag(hires_per_hour, 12) OVER (ORDER BY month_start) - 1), 1)
                                                                             AS yoy_change_pct,
    round(avg_temp_c - lag(avg_temp_c, 12) OVER (ORDER BY month_start), 1)    AS yoy_temp_change_c,
    round(100 * (wet_share - lag(wet_share, 12) OVER (ORDER BY month_start)), 1) AS yoy_wet_share_change_pp,
    round(100 * (1 - hours_observed / (24 * day(last_day(month_start)))), 1) AS pct_hours_missing,
    -- flag comparisons where either month misses >= 2% of its hours (e.g. Jan 2015 starts on the 4th)
    greatest(1 - hours_observed / (24 * day(last_day(month_start))),
             coalesce(1 - lag(hours_observed, 12) OVER (ORDER BY month_start)
                          / (24 * day(last_day(lag(month_start, 12) OVER (ORDER BY month_start)))), 0)) >= 0.02
                                                                             AS comparison_has_gaps
FROM monthly
ORDER BY month_start;
