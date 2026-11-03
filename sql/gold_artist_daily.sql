CREATE OR REPLACE TABLE `yt-vn-artists-pipeline.gold.artist_daily`
PARTITION BY run_date AS
WITH last_per_day AS (
  SELECT *
  FROM `yt-vn-artists-pipeline.silver.video_snapshots`
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY video_id, run_date ORDER BY ingested_at DESC) = 1
),
daily_videos AS (
  SELECT artist_name, run_date, video_id,
         view_count - LAG(view_count) OVER (
           PARTITION BY video_id ORDER BY run_date) AS views_gained
  FROM last_per_day
)
SELECT artist_name, run_date,
       SUM(views_gained) AS views_gained,
       RANK() OVER (PARTITION BY run_date ORDER BY SUM(views_gained) DESC) AS rank_in_day
FROM daily_videos
WHERE views_gained IS NOT NULL
GROUP BY artist_name, run_date;