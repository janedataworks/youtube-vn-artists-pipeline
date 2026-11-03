#Runs the Silver and Gold SQL transforms inside BigQuery (ELT). This module only submits SQL; no data is processed in Python.

import json

import pandas as pd

from google.cloud import bigquery

from utils.config import BQ_LOCATION, CHANNELS_FILE, PROJECT_ID, ROOT
from utils.logger import get_logger

log = get_logger(__name__)
SQL_DIR = ROOT / "sql"


def run_sql_files(files):
    client = bigquery.Client(project=PROJECT_ID, location=BQ_LOCATION)
    for name in files:
        client.query((SQL_DIR / name).read_text()).result()
        log.info("ran %s", name)
        
        
def load_dim_artists():
    channels = json.loads(CHANNELS_FILE.read_text())
    df = pd.DataFrame(channels).rename(columns={"name": "artist_name"})
    df["list_order"] = range(1, len(df) + 1)
    client = bigquery.Client(project=PROJECT_ID, location=BQ_LOCATION)
    job = client.load_table_from_dataframe(
        df,
        f"{PROJECT_ID}.silver.dim_artists",
        job_config=bigquery.LoadJobConfig(write_disposition="WRITE_TRUNCATE"),
    )
    job.result()
    log.info("loaded %d rows into silver.dim_artists", len(df))