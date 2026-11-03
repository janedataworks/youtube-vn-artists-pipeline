CREATE OR REPLACE TABLE `yt-vn-artists-pipeline.silver.channel_snapshots`
PARTITION BY run_date AS
SELECT
  c.channel_id,
  a.artist_name,
  c.run_date,
  c.run_slot,
  c.ingested_at,
  c.subscriber_count,
  c.view_count,
  c.video_count,
  c.subscriber_count - LAG(c.subscriber_count) OVER w AS subscriber_change,
  c.view_count - LAG(c.view_count) OVER w AS view_change
FROM `yt-vn-artists-pipeline.silver.channels` AS c
JOIN `yt-vn-artists-pipeline.silver.dim_artists` AS a
  ON a.channel_id = c.channel_id
WINDOW w AS (PARTITION BY c.channel_id ORDER BY c.run_date, c.run_slot);