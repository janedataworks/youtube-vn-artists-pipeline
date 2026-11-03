-- Grain: artist x run x new/catalog. Question: when in the day do views grow fastest?
-- Each row covers the window ENDING at the run (Vietnam time):
-- slot 0 = 23:00-07:00, slot 1 = 07:00-15:00, slot 2 = 15:00-23:00.
CREATE OR REPLACE TABLE `yt-vn-artists-pipeline.gold.daily_shape`
PARTITION BY run_date AS
WITH first_seen AS (
  SELECT MIN(ingested_at) AS pipeline_start
  FROM `yt-vn-artists-pipeline.silver.video_snapshots`
),
deltas AS (
  SELECT
    v.artist_name,
    v.run_date,
    v.run_slot,
    v.ingested_at,
    v.published_at > f.pipeline_start AS is_new_release,
    v.view_count - LAG(v.view_count) OVER w AS views_gained,
    TIMESTAMP_DIFF(v.ingested_at, LAG(v.ingested_at) OVER w, MINUTE) / 60.0 AS hours_span
  FROM `yt-vn-artists-pipeline.silver.video_snapshots` AS v
  CROSS JOIN first_seen AS f
  WINDOW w AS (PARTITION BY v.video_id ORDER BY v.ingested_at)
)
SELECT
  artist_name,
  run_date,
  run_slot,
  CASE run_slot
    WHEN 0 THEN 'night 23-07'
    WHEN 1 THEN 'morning 07-15'
    ELSE 'evening 15-23'
  END AS time_window,
  ingested_at,
  is_new_release,
  MAX(hours_span) AS hours_span,
  ABS(MAX(hours_span) - 8) <= 0.5 AS is_regular_span,
  SUM(views_gained) AS views_gained,
  SAFE_DIVIDE(SUM(views_gained), MAX(hours_span)) AS views_per_hour
FROM deltas
WHERE views_gained IS NOT NULL
GROUP BY artist_name, run_date, run_slot, ingested_at, is_new_release;