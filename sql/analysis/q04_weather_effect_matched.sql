/* Q04 · How much does the weather change demand, like for like?
   ---------------------------------------------------------------------------
   Business question: rain falls more often in winter and at night, when demand
                      is low anyway. A raw average would overstate the effect.
                      How do hires compare with an otherwise similar dry hour?
   Method:            stratified (matched) comparison. Each hour is put in a
                      cell: same hour of the week, same calendar month, same
                      year. Inside each cell, hires in each weather condition
                      are compared with the cell's clear-sky
                      baseline; cell ratios are then averaged, weighted by the
                      number of hours in that condition.
   Technique:         multi-key GROUP BY, self-join of aggregates, weighted
                      average, comparison with the naive (unmatched) ratio.
*/
WITH cells AS (
    SELECT year, month, hour_of_week, weather_code, weather,
           count(*)   AS n_hours,
           avg(hires) AS avg_hires
    FROM mart.hour_features
    WHERE day_type <> 'holiday'
    GROUP BY ALL
),
baseline AS (                     -- clear sky in the same cell (the reference, as in the Python GLM)
    SELECT year, month, hour_of_week,
           sum(avg_hires * n_hours) / sum(n_hours) AS base_hires
    FROM cells
    WHERE weather_code = 1
    GROUP BY ALL
),
matched AS (
    SELECT c.weather_code, c.weather,
           sum(c.n_hours)                                                  AS n_hours_matched,
           sum(c.n_hours * c.avg_hires / b.base_hires) / sum(c.n_hours)    AS matched_ratio
    FROM cells c
    JOIN baseline b USING (year, month, hour_of_week)
    WHERE b.base_hires >= 50                       -- skip night cells with tiny baselines
    GROUP BY ALL
),
naive AS (
    SELECT weather_code,
           count(*) AS n_hours_total,
           avg(hires) / (SELECT avg(hires) FROM mart.hour_features
                         WHERE weather_code = 1 AND day_type <> 'holiday') AS naive_ratio
    FROM mart.hour_features
    WHERE day_type <> 'holiday'
    GROUP BY weather_code
)
SELECT
    m.weather,
    n.n_hours_total,
    m.n_hours_matched,
    round(100 * (n.naive_ratio - 1), 1)    AS naive_change_pct,
    round(100 * (m.matched_ratio - 1), 1)  AS matched_change_pct
FROM matched m
JOIN naive n USING (weather_code)
WHERE m.weather_code <> 1
ORDER BY m.weather_code;
