-- Grain: artist x day (UTC). Question: who gained the most views each day?
CREATE OR REPLACE TABLE `yt-vn-artists-pipeline.gold.artist_daily`
PARTITION BY run_date AS
WITH first_seen AS (
  SELECT MIN(ingested_at) AS pipeline_start
  FROM `yt-vn-artists-pipeline.silver.video_snapshots`
),
last_per_day AS (
  SELECT *
  FROM `yt-vn-artists-pipeline.silver.video_snapshots`
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY video_id, run_date ORDER BY ingested_at DESC) = 1
),
daily_videos AS (
  SELECT
    l.artist_name,
    l.run_date,
    -- a video published after pipeline start begins at 0 views,
    -- so its first-day views are its current view count
    COALESCE(
      l.view_count - LAG(l.view_count) OVER (PARTITION BY l.video_id ORDER BY l.run_date),
      IF(l.published_at > f.pipeline_start, l.view_count, NULL)
    ) AS views_gained
  FROM last_per_day AS l
  CROSS JOIN first_seen AS f
)
SELECT
  artist_name,
  run_date,
  SUM(views_gained) AS views_gained,
  RANK() OVER (PARTITION BY run_date ORDER BY SUM(views_gained) DESC) AS rank_in_day
FROM daily_videos
WHERE views_gained IS NOT NULL
GROUP BY artist_name, run_date;