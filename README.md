# YouTube VN Artists Pipeline

Daily YouTube statistics for the top 10 Vietnamese artists, collected by a
scheduled pipeline on Google Cloud and modeled in BigQuery with a Medallion
architecture (Bronze, Silver, Gold).

## Architecture

    YouTube Data API v3
            |
        Python (extract)
            |
      Parquet in GCS  ->  BigQuery bronze   (raw, append-only)
                                |
                          SQL transforms
                                |
                        BigQuery silver     (typed, deduplicated)
                                |
                        BigQuery gold       (dashboard-ready)

Runs on a Compute Engine VM (e2-small, europe-west4) via cron, twice a day.

## Data layers

- **Bronze**: API responses as returned, all columns kept as strings, plus
  `run_date` and `ingested_at`. Every run appends; nothing is overwritten.
- **Silver**: typed columns, ISO durations converted to seconds, one row per
  entity per run slot (morning or evening). Hidden likes stay NULL and are
  flagged in `likes_hidden`, not turned into zero.
- **Gold**: `dim_artists`, `channel_snapshots` and `video_snapshots` with
  change since the previous snapshot and hours since publication.

## Artist selection

Source: YouTube Charts, Top Artists Vietnam, weekly views, captured on
2026-11-01. Taken from the top down; excluded rank 1 (a TV show, not an
artist) and rank 11 (BIGBANG, not Vietnamese). Channel IDs were found through
the API and verified by hand; CONGB's channel was confirmed manually because
the name matches other channels.

## Schedule

Cron at 07:00 and 23:00 Vietnam time (VM timezone Asia/Ho_Chi_Minh), for about
20 days from 2026-11-02. Timestamps in the data are UTC.

## Run locally

    python -m venv .venv && source .venv/bin/activate
    pip install -r requirements.txt
    # .env must contain YOUTUBE_API_KEY=...
    python main.py --dry-run --limit-channels 1   # no writes
    python main.py --transform-only               # rebuild silver and gold

## Findings

(to be added after the dashboard)
