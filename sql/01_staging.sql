/* =============================================================================
   01_staging.sql — land the raw file unchanged
   -----------------------------------------------------------------------------
   london_merged.csv: hourly Santander Cycles hires in London (Transport for
   London open data) merged with hourly weather (freemeteo.com), 4 Jan 2015 to
   3 Jan 2017. Columns arrive with short names and numeric codes; nothing is
   renamed or decoded here, so every later step can be reconciled to the source.

   Run from the repository root:   duckdb data/bikes.duckdb < sql/01_staging.sql
   ========================================================================== */

CREATE SCHEMA IF NOT EXISTS staging;

CREATE OR REPLACE TABLE staging.london_merged AS
SELECT *
FROM read_csv('data/raw/london_merged.csv', header = true, sample_size = -1);
