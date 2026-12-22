/* Q02 · What does a day of hires look like?
   ---------------------------------------------------------------------------
   Business question: when does demand peak, and how different are workdays,
                      weekends and bank holidays?
   Technique:         conditional aggregation into columns, share of the
                      daily total with a window over the day type, peak flag.
*/
WITH by_hour AS (
    SELECT day_type, hour, avg(hires) AS avg_hires
    FROM mart.hour_features
    GROUP BY day_type, hour
)
SELECT
    hour,
    round(max(avg_hires) FILTER (WHERE day_type = 'workday'))   AS workday,
    round(max(avg_hires) FILTER (WHERE day_type = 'weekend'))   AS weekend,
    round(max(avg_hires) FILTER (WHERE day_type = 'holiday'))   AS holiday,
    round(100.0 * max(avg_hires) FILTER (WHERE day_type = 'workday')
          / sum(max(avg_hires) FILTER (WHERE day_type = 'workday')) OVER (), 1) AS workday_pct_of_day,
    round(100.0 * max(avg_hires) FILTER (WHERE day_type = 'weekend')
          / sum(max(avg_hires) FILTER (WHERE day_type = 'weekend')) OVER (), 1) AS weekend_pct_of_day
FROM by_hour
GROUP BY hour
ORDER BY hour;
