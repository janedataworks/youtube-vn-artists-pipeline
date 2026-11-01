import os
from pathlib import Path
from dotenv import load_dotenv

ROOT = Path(__file__).resolve().parent.parent
load_dotenv(ROOT / ".env")

PROJECT_ID = "yt-vn-artists-pipeline"
BUCKET = "yt-vn-artists-bronze-jdata1"
BQ_LOCATION = "europe-west4"
BRONZE_DATASET = "bronze"
CHANNELS_FILE = ROOT / "channels.json"

YOUTUBE_API_KEY = os.environ["YOUTUBE_API_KEY"]