/* Q06 · Which days broke the pattern, and why?
   ---------------------------------------------------------------------------
   Business question: find days whose demand was far from normal, so planners
                      can recognise the events behind them.
   Method:            each complete day is compared with the median of the same
                      weekday in the surrounding six weeks (±21 days, the day
                      itself excluded).
   Technique:         RANGE window frame with INTERVALs, median as a window
                      function, EXCLUDE CURRENT ROW, top-N per direction with
                      QUALIFY, LEFT JOIN to known events to explain outliers.
*/
WITH expected AS (
    SELECT d.*,
           median(hires)          OVER w                AS expected_hires,
           avg(wet_daytime_hours) OVER w                AS usual_wet_hours,
           avg(max_temp_c)        OVER w                AS usual_max_temp_c
    FROM core.hire_day d
    WINDOW w AS (PARTITION BY weekday ORDER BY hire_date
                 RANGE BETWEEN INTERVAL 21 DAYS PRECEDING AND INTERVAL 21 DAYS FOLLOWING
                 EXCLUDE CURRENT ROW)
)
SELECT
    hire_date,
    weekday,
    day_type,
    hires,
    round(expected_hires)                               AS expected_hires,
    round(100.0 * (hires / expected_hires - 1), 1)      AS pct_vs_expected,
    round(max_temp_c, 1)                                AS max_temp_c,
    wet_daytime_hours,
    nullif(concat_ws('; ',
        ev.event,
        CASE WHEN day_type = 'holiday' THEN 'bank holiday' END,
        CASE WHEN strftime(hire_date, '%m-%d') >= '12-24'
               OR strftime(hire_date, '%m-%d') <= '01-01' THEN 'Christmas-New Year week' END,
        CASE WHEN wet_daytime_hours >= 5 THEN wet_daytime_hours || ' daytime hours of rain' END,
        CASE WHEN hires > expected_hires AND wet_daytime_hours = 0 AND usual_wet_hours >= 1.5
             THEN format('dry, while the same weekday around it averaged {:.1f} hours of rain', usual_wet_hours) END,
        CASE WHEN hires > expected_hires AND max_temp_c - usual_max_temp_c >= 3
             THEN format('{:.0f} °C warmer than usual', max_temp_c - usual_max_temp_c) END
    ), '')                                              AS explanation,
    CASE WHEN hires > expected_hires THEN 'above' ELSE 'below' END AS direction
FROM expected
LEFT JOIN core.calendar_event ev ON ev.event_date = expected.hire_date
QUALIFY row_number() OVER (PARTITION BY hires > expected_hires
                           ORDER BY abs(hires / expected_hires - 1) DESC) <= 10
ORDER BY direction, abs(hires / expected_hires - 1) DESC;
