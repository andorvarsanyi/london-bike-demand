/* Q09 · How big are the busiest hours?
   ---------------------------------------------------------------------------
   Business question: for capacity and rebalancing, what are typical and
                      extreme hourly loads by day type and hour band?
   Technique:         ordered-set aggregates (percentile_cont), share of hours
                      above a threshold, ROLLUP for subtotals.
*/
SELECT
    coalesce(day_type, 'all')                                          AS day_type,
    coalesce(band, 'all hours')                                        AS hour_band,
    count(*)                                                           AS n_hours,
    round(percentile_cont(0.50) WITHIN GROUP (ORDER BY hires))         AS p50,
    round(percentile_cont(0.90) WITHIN GROUP (ORDER BY hires))         AS p90,
    round(percentile_cont(0.99) WITHIN GROUP (ORDER BY hires))         AS p99,
    max(hires)                                                         AS max_hires,
    round(100.0 * count(*) FILTER (WHERE hires >= 3000) / count(*), 1) AS pct_hours_3000_plus
FROM (
    SELECT day_type, hires,
           CASE WHEN hour BETWEEN 7 AND 9 OR hour BETWEEN 16 AND 19 THEN 'peaks 7-9, 16-19'
                WHEN hour BETWEEN 10 AND 15 THEN 'daytime 10-15'
                ELSE 'evening & night' END AS band
    FROM mart.hour_features
)
GROUP BY ROLLUP (day_type, band)
ORDER BY day_type NULLS LAST, band NULLS LAST;
