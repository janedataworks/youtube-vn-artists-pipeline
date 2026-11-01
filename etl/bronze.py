import io

import pandas as pd
from google.cloud import bigquery, storage

from utils.config import BRONZE_DATASET, BUCKET, BQ_LOCATION, PROJECT_ID
from utils.logger import get_logger

log = get_logger(__name__)


def _finalize(rows, run_date, ingested_at):
    df = pd.DataFrame(rows).astype("string")  # raw: giữ chuỗi, thiếu = null
    df["run_date"] = run_date
    df["ingested_at"] = pd.Timestamp(ingested_at)
    return df


def channels_to_df(items, run_date, ingested_at):
    rows = []
    for c in items:
        s, st, cd = c.get("snippet", {}), c.get("statistics", {}), c.get("contentDetails", {})
        rows.append({
            "channel_id": c.get("id"),
            "title": s.get("title"),
            "custom_url": s.get("customUrl"),
            "published_at": s.get("publishedAt"),
            "country": s.get("country"),
            "view_count": st.get("viewCount"),
            "subscriber_count": st.get("subscriberCount"),
            "hidden_subscriber_count": st.get("hiddenSubscriberCount"),
            "video_count": st.get("videoCount"),
            "uploads_playlist_id": cd.get("relatedPlaylists", {}).get("uploads"),
        })
    return _finalize(rows, run_date, ingested_at)


def videos_to_df(items, run_date, ingested_at):
    rows = []
    for v in items:
        s, st, cd = v.get("snippet", {}), v.get("statistics", {}), v.get("contentDetails", {})
        rows.append({
            "video_id": v.get("id"),
            "channel_id": s.get("channelId"),
            "title": s.get("title"),
            "published_at": s.get("publishedAt"),
            "category_id": s.get("categoryId"),
            "live_broadcast_content": s.get("liveBroadcastContent"),
            "duration": cd.get("duration"),
            "view_count": st.get("viewCount"),
            "like_count": st.get("likeCount"),
            "comment_count": st.get("commentCount"),
        })
    return _finalize(rows, run_date, ingested_at)


def upload_parquet(df, entity, run_date, ingested_at):
    buf = io.BytesIO()
    df.to_parquet(buf, index=False, coerce_timestamps="us", allow_truncated_timestamps=True)
    buf.seek(0)
    # giờ trong tên file: chạy lại cùng ngày không ghi đè, Bronze chỉ append
    path = f"bronze/{entity}/run_date={run_date}/{entity}_{ingested_at:%H%M%S}.parquet"
    blob = storage.Client(project=PROJECT_ID).bucket(BUCKET).blob(path)
    blob.upload_from_file(buf, content_type="application/octet-stream")
    uri = f"gs://{BUCKET}/{path}"
    log.info("uploaded %s (%d rows)", uri, len(df))
    return uri


def load_to_bigquery(uri, table_name):
    client = bigquery.Client(project=PROJECT_ID, location=BQ_LOCATION)
    job_config = bigquery.LoadJobConfig(
        source_format=bigquery.SourceFormat.PARQUET,
        write_disposition=bigquery.WriteDisposition.WRITE_APPEND,
        time_partitioning=bigquery.TimePartitioning(field="run_date"),
    )
    table_id = f"{PROJECT_ID}.{BRONZE_DATASET}.{table_name}"
    job = client.load_table_from_uri(uri, table_id, job_config=job_config)
    job.result()
    log.info("loaded %d rows into %s", job.output_rows, table_id)