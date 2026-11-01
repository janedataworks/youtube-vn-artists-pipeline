CREATE OR REPLACE TABLE `yt-vn-artists-pipeline.silver.channels`
PARTITION BY run_date AS
SELECT
  channel_id,
  title AS channel_title,
  custom_url,
  SAFE_CAST(published_at AS TIMESTAMP) AS published_at,
  country,
  SAFE_CAST(view_count AS INT64) AS view_count,
  SAFE_CAST(subscriber_count AS INT64) AS subscriber_count,
  SAFE_CAST(hidden_subscriber_count AS BOOL) AS hidden_subscriber_count,
  SAFE_CAST(video_count AS INT64) AS video_count,
  uploads_playlist_id,
  run_date,
  DIV(EXTRACT(HOUR FROM ingested_at), 12) AS run_slot,
  ingested_at
FROM `yt-vn-artists-pipeline.bronze.channels_raw`
QUALIFY ROW_NUMBER() OVER (
  PARTITION BY channel_id, run_date, DIV(EXTRACT(HOUR FROM ingested_at), 12)
  ORDER BY ingested_at DESC
) = 1;