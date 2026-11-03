import argparse
import json
from datetime import datetime, timezone

from etl import bronze, extract, transform
from utils.config import CHANNELS_FILE
from utils.logger import get_logger

log = get_logger("main")

SILVER_CLEAN_FILES = ["silver_channels.sql", "silver_videos.sql"]
SILVER_MODEL_FILES = ["silver_channel_snapshots.sql", "silver_video_snapshots.sql"]
GOLD_FILES = [
    "gold_artist_daily.sql",
    "gold_catalog_vs_new.sql",
    "gold_momentum_by_video.sql",
    "gold_daily_shape.sql",
    "gold_top_video_per_run.sql",
]


def run_transforms():
    transform.run_sql_files(SILVER_CLEAN_FILES)
    transform.load_dim_artists()
    transform.run_sql_files(SILVER_MODEL_FILES)
    transform.run_sql_files(GOLD_FILES)


def parse_args():
    p = argparse.ArgumentParser(description="YouTube VN artists pipeline")
    p.add_argument("--limit-channels", type=int, default=None,
                   help="Only process the first N channels (testing, saves API quota)")
    p.add_argument("--dry-run", action="store_true",
                   help="Extract and build DataFrames only; no GCS upload, no BigQuery load")
    p.add_argument("--transform-only", action="store_true",
                   help="Only run the Silver and Gold transforms on existing Bronze data; no API calls")
    return p.parse_args()


def main():
    args = parse_args()

    if args.transform_only:
        run_transforms()
        return

    ingested_at = datetime.now(timezone.utc)
    run_date = ingested_at.date()

    channels = json.loads(CHANNELS_FILE.read_text())
    if args.limit_channels:
        channels = channels[:args.limit_channels]
    channel_ids = [c["channel_id"] for c in channels]

    youtube = extract.get_client()

    channel_items = extract.extract_channels(youtube, channel_ids)
    if len(channel_items) != len(channel_ids):
        raise RuntimeError(f"API returned {len(channel_items)} of {len(channel_ids)} channels")
    log.info("extracted %d channels", len(channel_items))

    video_items = []
    for c in channel_items:
        uploads = c["contentDetails"]["relatedPlaylists"]["uploads"]
        ids = extract.extract_video_ids(youtube, uploads)
        video_items += extract.extract_videos(youtube, ids)
        log.info("%s: %d videos", c["snippet"]["title"], len(ids))

    for entity, items, to_df, table in [
        ("channels", channel_items, bronze.channels_to_df, "channels_raw"),
        ("videos", video_items, bronze.videos_to_df, "videos_raw"),
    ]:
        df = to_df(items, run_date, ingested_at)
        if args.dry_run:
            log.info("[dry-run] %s: %d rows, %d columns", entity, len(df), len(df.columns))
            continue
        uri = bronze.upload_parquet(df, entity, run_date, ingested_at)
        bronze.load_to_bigquery(uri, table)

    if not args.dry_run:
        run_transforms()

    log.info("done%s", " (dry-run, nothing written)" if args.dry_run else "")


if __name__ == "__main__":
    main()