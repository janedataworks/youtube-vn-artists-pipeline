CREATE OR REPLACE TABLE `yt-vn-artists-pipeline.silver.video_snapshots`
PARTITION BY run_date AS
SELECT
  v.video_id,
  v.channel_id,
  a.artist_name,
  v.title,
  v.published_at,
  v.duration_seconds,
  v.run_date,
  v.run_slot,
  v.ingested_at,
  v.view_count,
  v.like_count,
  v.comment_count,
  v.view_count - LAG(v.view_count) OVER w AS view_change,
  TIMESTAMP_DIFF(v.ingested_at, v.published_at, HOUR) AS hours_since_published
FROM `yt-vn-artists-pipeline.silver.videos` AS v
JOIN `yt-vn-artists-pipeline.silver.dim_artists` AS a
  ON a.channel_id = v.channel_id
WINDOW w AS (PARTITION BY v.video_id ORDER BY v.run_date, v.run_slot);