-- Grain: video x day (UTC). Question: which videos are accelerating?
-- Rank is computed separately for catalog and new videos within each artist.
CREATE OR REPLACE TABLE `yt-vn-artists-pipeline.gold.momentum_by_video`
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
daily AS (
  SELECT
    l.artist_name,
    l.video_id,
    l.title,
    l.published_at,
    l.duration_seconds,
    l.run_date,
    l.view_count,
    l.published_at > f.pipeline_start AS is_new_release,
    l.view_count - LAG(l.view_count) OVER w AS views_gained,
    SAFE_DIVIDE(l.view_count - LAG(l.view_count) OVER w, LAG(l.view_count) OVER w) AS pct_growth
  FROM last_per_day AS l
  CROSS JOIN first_seen AS f
  WINDOW w AS (PARTITION BY l.video_id ORDER BY l.run_date)
)
SELECT
  *,
  RANK() OVER (
    PARTITION BY artist_name, run_date, is_new_release
    ORDER BY views_gained DESC) AS growth_rank
FROM daily
WHERE views_gained IS NOT NULL;