/* Q05 · Who reacts to temperature: commuters or leisure riders?
   ---------------------------------------------------------------------------
   Business question: how much does demand rise from a cold to a warm hour,
                      separately for the workday 8am commute and for weekend
                      afternoons?
   Technique:         binning with floor(), conditional aggregation, index to
                      the 8–10 °C band with a window (first_value).
*/
WITH binned AS (
    SELECT
        CASE WHEN day_type = 'workday' AND hour = 8              THEN 'Workday 8am'
             WHEN day_type = 'workday' AND hour = 17             THEN 'Workday 5pm'
             WHEN day_type = 'weekend' AND hour BETWEEN 12 AND 16 THEN 'Weekend 12-4pm'
        END                                          AS slot,
        2 * floor(feels_like_c / 2)                  AS feels_like_band_c,
        hires
    FROM mart.hour_features
    WHERE NOT is_wet
),
agg AS (
    SELECT slot, feels_like_band_c, count(*) AS n_hours, avg(hires) AS avg_hires
    FROM binned
    WHERE slot IS NOT NULL
    GROUP BY ALL
    HAVING count(*) >= 15                          -- enough hours for a stable mean
)
SELECT
    slot,
    feels_like_band_c,
    n_hours,
    round(avg_hires)                                                         AS avg_hires,
    round(100.0 * avg_hires / first_value(avg_hires) OVER (
              PARTITION BY slot ORDER BY abs(feels_like_band_c - 8))) AS index_vs_8c
FROM agg
ORDER BY slot, feels_like_band_c;
