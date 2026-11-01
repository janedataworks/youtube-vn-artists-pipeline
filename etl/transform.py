from google.cloud import bigquery

from utils.config import BQ_LOCATION, PROJECT_ID, ROOT
from utils.logger import get_logger

log = get_logger(__name__)
SQL_DIR = ROOT / "sql"


def run_sql_files(files):
    client = bigquery.Client(project=PROJECT_ID, location=BQ_LOCATION)
    for name in files:
        client.query((SQL_DIR / name).read_text()).result()
        log.info("ran %s", name)