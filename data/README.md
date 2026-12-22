# Data

## Source

**London bike sharing dataset**, compiled by Hristo Mavrodiev and published on Kaggle:
<https://www.kaggle.com/datasets/hmavrodiev/london-bike-sharing-dataset>

| Fields | Original source |
|---|---|
| `cnt` (hires) | Transport for London cycle hire journey data (Powered by TfL Open Data). New hires counted by start hour; according to the dataset description, long-duration hires are not counted. |
| `t1`, `t2`, `hum`, `wind_speed`, `weather_code` | freemeteo.com, hourly observations for London |
| `is_holiday` | gov.uk bank holidays |
| `is_weekend`, `season` | derived by the dataset's author |

Please check the Kaggle page and TfL's open-data terms before reusing the data outside this project.

## File in this repository

| | |
|---|---|
| File | `raw/london_merged.csv` (as downloaded) |
| Rows × columns | 17,414 × 10 |
| Period | 4 Jan 2015 00:00 to 3 Jan 2017 23:00 |
| SHA-256 | `db881c26314329377f81265480856f2fe4fb049fc1e79bd5f548813c99c4c446` |

## Data dictionary

| Raw column | Clean name (`core.hire_hour`) | Meaning |
|---|---|---|
| `timestamp` | `ts` | start of the hour (time zone not documented; see the clock-change note below) |
| `cnt` | `hires` | new bike hires started in that hour |
| `t1` | `temp_c` | air temperature, °C |
| `t2` | `feels_like_c` | "feels like" temperature, °C |
| `hum` | `humidity_pct` | relative humidity, % |
| `wind_speed` | `wind_kmh` | wind speed, km/h |
| `weather_code` | `weather_code` → `core.weather_code.weather` | 1 clear · 2 scattered clouds · 3 broken clouds · 4 cloudy · 7 rain / light rain · 10 rain with thunderstorm · 26 snowfall · 94 freezing fog (never observed) |
| `is_holiday` | `is_holiday` | 1 on England & Wales bank holidays (verified against `core.bank_holiday`) |
| `is_weekend` | `is_weekend` | 1 on Saturdays and Sundays (verified against the calendar) |
| `season` | `season` | 0 spring · 1 summer · 2 autumn · 3 winter (meteorological; verified against the month) |

## Properties found during the build

All tested in `sql/03_data_quality.sql`:

* **130 hours are missing** (0.74% of 17,544), in 30 gaps; the longest runs 37 hours from 1 Sep 2016, 23:00, so 2 September 2016 has no data at all. 35 days have fewer than 24 hours.
* **Clock changes:** each of the four clock-change days has missing hours, but not in one clean pattern: 02:00 on 29 March 2015 (and the only zero-hire hour in the file is 01:00 that night), 01:00–10:00 on 27 March 2016, and 23:00 on both autumn change days, where a clean switch to winter time would duplicate 01:00 instead. This looks like an export quirk around daylight saving; the hours are treated as missing.
* **Flags are correct:** weekend, holiday and season flags match the calendar, the official holiday list and the month in every row.
* **External check:** the two Tube-strike days (9 July and 6 August 2015) total 72,504 and 63,468 hires, 0.8% below TfL's published figures of 73,094 and 63,963.
