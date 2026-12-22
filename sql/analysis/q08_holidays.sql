/* Q08 · Does a bank holiday behave like a Sunday?
   ---------------------------------------------------------------------------
   Business question: for staffing and rebalancing, which normal day is the
                      best template for a bank holiday?
   Technique:         correlation of hourly profiles (corr aggregate) and mean
                      absolute difference between profiles, via a join of two
                      24-hour profiles.
*/
WITH profile AS (
    SELECT CASE WHEN day_type = 'holiday' THEN 'Bank holiday' ELSE dayname(ts) END AS day_kind,
           hour,
           avg(hires) AS avg_hires
    FROM mart.hour_features
    GROUP BY ALL
),
holiday AS (SELECT hour, avg_hires FROM profile WHERE day_kind = 'Bank holiday')
SELECT
    p.day_kind                                                    AS compared_with,
    round(corr(p.avg_hires, h.avg_hires), 3)                      AS profile_correlation,
    round(avg(abs(p.avg_hires - h.avg_hires)))                    AS mean_abs_diff_per_hour,
    round(sum(p.avg_hires))                                       AS day_total,
    round(sum(h.avg_hires))                                       AS bank_holiday_total
FROM profile p
JOIN holiday h USING (hour)
WHERE p.day_kind <> 'Bank holiday'
GROUP BY p.day_kind
ORDER BY mean_abs_diff_per_hour;
