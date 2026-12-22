from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DB_PATH = ROOT / "data" / "bikes.duckdb"
FIG_DIR = ROOT / "reports" / "figures"
TAB_DIR = ROOT / "reports" / "tables"
RESULTS = ROOT / "reports" / "results.json"
PIPELINE = ["01_staging.sql", "02_model.sql", "03_data_quality.sql"]
SOURCE_NOTE = "Source: TfL cycle hire data (Powered by TfL Open Data) and freemeteo.com weather, compiled by H. Mavrodiev on Kaggle"
