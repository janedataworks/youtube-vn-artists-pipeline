-- Grain: artist x day (UTC). Question: do views come from the old catalog or new releases?
-- "New" = published after the first pipeline snapshot.
CREATE OR REPLACE TABLE `yt-vn-artists-pipeline.gold.catalog_vs_new`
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
    l.run_date,
    l.published_at > f.pipeline_start AS is_new_release,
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
  SUM(IF(is_new_release, 0, views_gained)) AS catalog_views_gained,
  SUM(IF(is_new_release, views_gained, 0)) AS new_views_gained,
  SUM(views_gained) AS total_views_gained,
  SAFE_DIVIDE(SUM(IF(is_new_release, views_gained, 0)), SUM(views_gained)) AS new_share,
  COUNTIF(is_new_release) AS new_videos
FROM daily
WHERE views_gained IS NOT NULL
GROUP BY artist_name, run_date;