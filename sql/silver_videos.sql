CREATE OR REPLACE TABLE `yt-vn-artists-pipeline.silver.videos`
PARTITION BY run_date AS
SELECT
  video_id,
  channel_id,
  title,
  SAFE_CAST(published_at AS TIMESTAMP) AS published_at,
  SAFE_CAST(category_id AS INT64) AS category_id,
  live_broadcast_content,
  IFNULL(SAFE_CAST(REGEXP_EXTRACT(duration, r'(\d+)H') AS INT64), 0) * 3600
  + IFNULL(SAFE_CAST(REGEXP_EXTRACT(duration, r'(\d+)M') AS INT64), 0) * 60
  + IFNULL(SAFE_CAST(REGEXP_EXTRACT(duration, r'(\d+)S') AS INT64), 0) AS duration_seconds,
  SAFE_CAST(view_count AS INT64) AS view_count,
  SAFE_CAST(like_count AS INT64) AS like_count,
  like_count IS NULL AS likes_hidden,
  SAFE_CAST(comment_count AS INT64) AS comment_count,
  run_date,
  DIV(EXTRACT(HOUR FROM ingested_at), 12) AS run_slot,
  ingested_at
FROM `yt-vn-artists-pipeline.bronze.videos_raw`
QUALIFY ROW_NUMBER() OVER (
  PARTITION BY video_id, run_date, DIV(EXTRACT(HOUR FROM ingested_at), 12)
  ORDER BY ingested_at DESC
) = 1;