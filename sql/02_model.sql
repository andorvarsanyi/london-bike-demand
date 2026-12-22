/* =============================================================================
   02_model.sql — typed core model and analytical layer
   -----------------------------------------------------------------------------
   staging.london_merged ─► core.weather_code   decoded weather codes (dimension)
                         ─► core.bank_holiday   official England & Wales bank holidays
                            core.calendar_event known events (Tube strikes, Christmas Day)
                         ─► core.hire_hour      one typed row per observed hour
                         ─► core.hour_spine     every hour in the period, observed or not
                         ─► core.hire_day       daily totals for complete days
                         ─► mart.hour_features  model-ready hourly table (SQL + Python)

   Design decisions (tested in 03_data_quality.sql):
   * Codes are decoded with explicit dimension tables, so an unknown code fails
     a check instead of silently becoming NULL.
   * The holiday flag is verified against the official bank-holiday list.
   * Missing hours are made visible with a complete hourly spine instead of
     being ignored; daily totals are only computed for complete days.
   ========================================================================== */

CREATE SCHEMA IF NOT EXISTS core;
CREATE SCHEMA IF NOT EXISTS mart;

DROP VIEW  IF EXISTS mart.hour_features;
DROP TABLE IF EXISTS core.hire_day;
DROP TABLE IF EXISTS core.hour_spine;
DROP TABLE IF EXISTS core.hire_hour;
DROP TABLE IF EXISTS core.weather_code;
DROP TABLE IF EXISTS core.bank_holiday;
DROP TABLE IF EXISTS core.calendar_event;

-- ---------------------------------------------------------------------------
-- 1. Dimensions
-- ---------------------------------------------------------------------------
CREATE TABLE core.weather_code (
    weather_code  INTEGER PRIMARY KEY,
    weather       VARCHAR NOT NULL,
    is_wet        BOOLEAN NOT NULL
);
INSERT INTO core.weather_code VALUES
    (1,  'Clear',                   false),
    (2,  'Scattered clouds',        false),
    (3,  'Broken clouds',           false),
    (4,  'Cloudy',                  false),
    (7,  'Rain / light rain',       true),
    (10, 'Rain with thunderstorm',  true),
    (26, 'Snowfall',                true),
    (94, 'Freezing fog',            false);     -- documented, never observed

CREATE TABLE core.bank_holiday (
    holiday_date  DATE PRIMARY KEY,
    holiday       VARCHAR NOT NULL
);
INSERT INTO core.bank_holiday VALUES      -- England & Wales, gov.uk
    ('2015-01-01', 'New Year''s Day'),     ('2015-04-03', 'Good Friday'),
    ('2015-04-06', 'Easter Monday'),       ('2015-05-04', 'Early May bank holiday'),
    ('2015-05-25', 'Spring bank holiday'), ('2015-08-31', 'Summer bank holiday'),
    ('2015-12-25', 'Christmas Day'),       ('2015-12-28', 'Boxing Day (substitute)'),
    ('2016-01-01', 'New Year''s Day'),     ('2016-03-25', 'Good Friday'),
    ('2016-03-28', 'Easter Monday'),       ('2016-05-02', 'Early May bank holiday'),
    ('2016-05-30', 'Spring bank holiday'), ('2016-08-29', 'Summer bank holiday'),
    ('2016-12-26', 'Boxing Day'),          ('2016-12-27', 'Christmas Day (substitute)'),
    ('2017-01-02', 'New Year''s Day (substitute)');

-- Known events, from TfL press releases, used only to label results (never as model input)
CREATE TABLE core.calendar_event (
    event_date  DATE PRIMARY KEY,
    event       VARCHAR NOT NULL
);
INSERT INTO core.calendar_event VALUES
    ('2015-07-09', 'Tube strike: no Underground service'),
    ('2015-08-06', 'Tube strike: no Underground service'),
    ('2015-08-22', 'Free-access weekend (Santander Cycles 5th birthday)'),
    ('2015-08-23', 'Free-access weekend (Santander Cycles 5th birthday)'),
    ('2015-12-25', 'Christmas Day: no Tube, buses or trains'),
    ('2016-12-25', 'Christmas Day: no Tube, buses or trains');

-- ---------------------------------------------------------------------------
-- 2. Hourly fact table: typed, renamed, decoded
-- ---------------------------------------------------------------------------
CREATE TABLE core.hire_hour (
    ts              TIMESTAMP PRIMARY KEY,
    hire_date       DATE      NOT NULL,
    hour            TINYINT   NOT NULL CHECK (hour BETWEEN 0 AND 23),
    hires           INTEGER   NOT NULL CHECK (hires >= 0),        -- new bike hires started in the hour
    temp_c          DOUBLE    CHECK (temp_c BETWEEN -20 AND 45),
    feels_like_c    DOUBLE    CHECK (feels_like_c BETWEEN -30 AND 50),
    humidity_pct    DOUBLE    CHECK (humidity_pct BETWEEN 0 AND 100),
    wind_kmh        DOUBLE    CHECK (wind_kmh >= 0),
    weather_code    INTEGER   REFERENCES core.weather_code (weather_code),
    is_holiday      BOOLEAN   NOT NULL,
    is_weekend      BOOLEAN   NOT NULL,
    season          VARCHAR   NOT NULL CHECK (season IN ('spring', 'summer', 'autumn', 'winter'))
);

INSERT INTO core.hire_hour
SELECT
    "timestamp",
    CAST("timestamp" AS DATE),
    hour("timestamp"),
    cnt,
    t1,
    t2,
    hum,
    wind_speed,
    CAST(weather_code AS INTEGER),
    is_holiday = 1,
    is_weekend = 1,
    CASE CAST(season AS INTEGER) WHEN 0 THEN 'spring' WHEN 1 THEN 'summer'
                                 WHEN 2 THEN 'autumn' WHEN 3 THEN 'winter' END
FROM staging.london_merged;

-- ---------------------------------------------------------------------------
-- 3. Complete hourly spine: every hour between the first and last observation
-- ---------------------------------------------------------------------------
CREATE TABLE core.hour_spine AS
SELECT s.ts,
       h.ts IS NULL AS is_missing
FROM (SELECT unnest(generate_series(min(ts), max(ts), INTERVAL 1 HOUR)) AS ts
      FROM core.hire_hour) s
LEFT JOIN core.hire_hour h USING (ts);

-- ---------------------------------------------------------------------------
-- 4. Daily table (complete days only: 24 observed hours)
-- ---------------------------------------------------------------------------
CREATE TABLE core.hire_day AS
SELECT
    h.hire_date,
    dayname(h.hire_date)                                          AS weekday,
    CASE WHEN b.holiday_date IS NOT NULL THEN 'holiday'
         WHEN any_value(h.is_weekend)     THEN 'weekend'
         ELSE 'workday' END                                       AS day_type,
    count(*)                                                      AS hours_observed,
    sum(h.hires)                                                  AS hires,
    max(h.temp_c)                                                 AS max_temp_c,
    avg(h.temp_c) FILTER (WHERE h.hour BETWEEN 7 AND 19)          AS daytime_temp_c,
    count(*) FILTER (WHERE w.is_wet AND h.hour BETWEEN 7 AND 19)  AS wet_daytime_hours
FROM core.hire_hour h
JOIN core.weather_code w USING (weather_code)
LEFT JOIN core.bank_holiday b ON b.holiday_date = h.hire_date
GROUP BY h.hire_date, b.holiday_date
HAVING count(*) = 24;

-- ---------------------------------------------------------------------------
-- 5. mart.hour_features: one row per observed hour, ready for analysis and
--    modelling. Lags look up the same hour 1 and 7 days earlier by timestamp
--    (not by row position), so missing hours cannot shift them.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW mart.hour_features AS
SELECT
    h.ts,
    h.hire_date,
    h.hour,
    isodow(h.ts)                                                   AS iso_weekday,   -- 1 = Monday
    (isodow(h.ts) - 1) * 24 + h.hour                               AS hour_of_week,  -- 0..167
    month(h.ts)                                                    AS month,
    year(h.ts)                                                     AS year,
    CASE WHEN h.is_holiday THEN 'holiday'
         WHEN h.is_weekend THEN 'weekend'
         ELSE 'workday' END                                        AS day_type,
    h.season,
    h.hires,
    h.temp_c,
    h.feels_like_c,
    h.humidity_pct,
    h.wind_kmh,
    h.weather_code,
    w.weather,
    w.is_wet,
    d1.hires                                                       AS hires_lag_24h,
    d7.hires                                                       AS hires_lag_168h
FROM core.hire_hour h
JOIN core.weather_code w USING (weather_code)
LEFT JOIN core.hire_hour d1 ON d1.ts = h.ts - INTERVAL 24 HOUR
LEFT JOIN core.hire_hour d7 ON d7.ts = h.ts - INTERVAL 168 HOUR;
