-- Grain: artist x run. Question: which video gained the most views in each run,
-- how old is it, and is it an old catalog hit coming back to life?
CREATE OR REPLACE TABLE `yt-vn-artists-pipeline.gold.top_video_per_run`
PARTITION BY run_date AS
WITH first_seen AS (
  SELECT MIN(ingested_at) AS pipeline_start
  FROM `yt-vn-artists-pipeline.silver.video_snapshots`
),
deltas AS (
  SELECT
    v.artist_name,
    v.video_id,
    v.title,
    v.published_at,
    v.duration_seconds,
    v.run_date,
    v.run_slot,
    v.ingested_at,
    v.view_count,
    v.published_at > f.pipeline_start AS is_new_release,
    v.view_count - LAG(v.view_count) OVER w AS views_gained,
    TIMESTAMP_DIFF(v.ingested_at, LAG(v.ingested_at) OVER w, MINUTE) / 60.0 AS hours_span,
    RANK() OVER (
      PARTITION BY v.artist_name, v.ingested_at
      ORDER BY v.view_count DESC) AS lifetime_rank
  FROM `yt-vn-artists-pipeline.silver.video_snapshots` AS v
  CROSS JOIN first_seen AS f
  WINDOW w AS (PARTITION BY v.video_id ORDER BY v.ingested_at)
),
ranked AS (
  SELECT
    *,
    ROUND(TIMESTAMP_DIFF(ingested_at, published_at, DAY) / 365.25, 1) AS age_years,
    SAFE_DIVIDE(views_gained, hours_span) AS views_per_hour,
    SAFE_DIVIDE(views_gained, SUM(views_gained) OVER (PARTITION BY artist_name, ingested_at)) AS share_of_artist_gain,
    ROW_NUMBER() OVER (
      PARTITION BY artist_name, ingested_at
      ORDER BY views_gained DESC) AS gain_rank
  FROM deltas
  WHERE views_gained IS NOT NULL
)
SELECT *
FROM ranked
WHERE gain_rank <= 3;