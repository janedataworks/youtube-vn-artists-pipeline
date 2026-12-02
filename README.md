# YouTube VN Artists Pipeline

Scheduled pipeline that tracks YouTube channel and video statistics for 10 top Vietnamese artists, three times a day. Data lands in BigQuery and is modeled with a Medallion architecture (Bronze, Silver, Gold) using ELT: Python extracts and loads raw data, and all transformations run as SQL inside BigQuery.

**Live dashboard:** https://janedataworks.github.io/youtube-vn-artists-pipeline/

## Dashboard

A dashboard HTML page built from the Gold marts for 03–23 Nov 2026. It has three views:

- **Leaderboard**: who gained the most views over the 21 days and who led each day.
- **View sources**: how views split between new releases and the older catalog.
- **Artist profile**: one artist at a time, with daily views, the videos that drive them and an A&R diagnosis.

## Project context

A Vietnamese music marketing team promotes a roster of artists on YouTube. Weekly chart rankings show who is on top, but not why, so they do not help with three decisions the team has to make:

- **Which artists to prioritise:** who gains the most views day after day, and whether the lead holds or is a one-day spike.
- **Where to spend the promotion budget:** whether an artist's growth comes from new releases or from older songs in the catalog.
- **What to push next for each artist:** how much of their views depend on one or two videos, and whether momentum is rising or fading.

The pipeline collects view counts three times a day for 21 days (03–23 Nov 2026). The dashboard answers each question on its own view: Leaderboard, View sources and Artist profile.


## Data Architecture


    1. DATA ACQUISITION
       YouTube Data API v3
                |
       Python (extract), 3 runs a day on a VM
                |
                v
    2. DATA ENGINEERING
       Parquet files in Cloud Storage --> BigQuery bronze   raw, append-only
                                                |
                                      SQL (run inside BigQuery)
                                                |
                                                v
    3. DATA MODELING
                                           BigQuery silver   typed, deduplicated, modeled
                                                |
                                                v
                                           BigQuery gold     marts for BI questions
                                                |
                                                v
    4. ANALYSIS AND STORYTELLING
       Static HTML dashboard (GitHub Pages), read from gold only


## Data layers

**Bronze** keeps API responses as returned: every column is a string, plus `run_date` and `ingested_at`. Each run appends new rows and nothing is overwritten, so reruns create duplicates by design. The raw Parquet files are also kept in Cloud Storage.

**Silver** turns Bronze into typed, deduplicated tables and a small star schema.

| Table | Content |
|---|---|
| `channels`, `videos` | Typed and deduplicated: one row per entity per run slot. Hidden likes stay NULL and are flagged in `likes_hidden`. ISO durations are converted to seconds. |
| `dim_artists` | Artist name, channel ID and chart order, loaded from `channels.json`. |
| `channel_snapshots`, `video_snapshots` | Joined with `dim_artists`, with change since the previous run and hours since publication. |

**Gold** has one mart per business question.

| Mart | Grain | Question |
|---|---|---|
| `artist_daily` | artist x day | Who gained the most views each day? |
| `catalog_vs_new` | artist x day | Do views come from the old catalog or from new releases? |
| `momentum_by_video` | video x day | Which videos are accelerating? |
| `daily_shape` | artist x run | At what time of day do views grow fastest? |
| `top_video_per_run` | artist x run | Which videos gained the most in each run, and how old are they? |

## Definitions

- A video is **new** if it was published after the first pipeline snapshot, otherwise it belongs to the **catalog**. The cutoff is read from the data, not hardcoded.
- A new video starts at zero views, so its first-day gain is its current view count.
- All timestamps and `run_date` are UTC. `run_slot` is `DIV(hour, 8)` of the run time: 0 = 00:00 UTC, 1 = 08:00 UTC, 2 = 16:00 UTC.

## Schedule

Cron on the VM (timezone Asia/Ho_Chi_Minh):

| Run | Vietnam time | UTC | run_slot |
|---|---|---|---|
| Morning | 07:00 | 00:00 | 0 |
| Midday | 15:00 | 08:00 | 1 |
| Night | 23:00 | 16:00 | 2 |

Morning and night are the course requirement. The midday run was added to compare view growth across three equal 8-hour windows. Collection runs for about 20 days from 2026-11-02, then the VM is stopped.

## Artist selection

Source: YouTube Charts, Top Artists Vietnam (weekly views), captured on 2026-11-01. Artists are taken from the top down, skipping entries that are not Vietnamese artists: rank 1 (a TV show) and rank 11 (BIGBANG). Rank 12 was taken instead. Channel IDs were found through the API and checked by hand. The CONGB and DONAL channels were confirmed manually because their names match other channels. Channel titles on YouTube differ from chart names, which is why `dim_artists` exists.

## Run locally

    python -m venv .venv && source .venv/bin/activate
    pip install -r requirements.txt
    gcloud auth application-default login
    # .env must contain YOUTUBE_API_KEY=...

    python main.py --dry-run --limit-channels 1   # extract only, writes nothing
    python main.py --transform-only               # rebuild Silver and Gold from Bronze
    python main.py                                # full run

## Limitations

- **Daily gains come from snapshots, not live counts.** `view_count` is cumulative, so each day's gain is the difference between the 23:00 (Vietnam time) snapshots of two days. All 21 days have that snapshot, so every day covers exactly 24 hours. One midday run is missing (03 Nov) and YouTube recounts created a few small negative gains (−584 views in total, against about 107.6 million gained); neither changes any figure on the dashboard. A single day can still be slightly off if YouTube updates a count late.
- **21 days is a short window.** Songs released just before 03 Nov count as catalog, and the momentum figure (last 7 days vs first 7) can swing on a single release or event.
- **Official channels only.** Views on label, distributor or fan channels are not counted, so artists who release mainly through a label look smaller than they are.
- **Views only, no causes.** The data has no traffic sources, ad spend or watch time, so the dashboard shows where growth happened, not why. The A&R next steps are suggestions from view patterns, not tested results.

## Recommendations

- **Collect for longer.** Run the pipeline for 60–90 days so release cycles, spikes and steady catalog growth can be told apart, and momentum is measured over more than one week.
- **Track every channel an artist releases on.** Add label, distributor and auto-generated Topic channels to `channels.json`, so artists who release through a label are not undercounted.
- **Add causes, not only views.** With access from the artists or labels, pull YouTube Analytics (traffic sources, watch time, audience retention) and join campaign dates and ad spend, so the dashboard can explain why views grew.
- **Make runs reliable.** Move the VM cron to a managed scheduler, alert on failed or late runs, and add data quality checks on Silver and Gold (missing runs, negative gains, duplicate snapshots).
- **Refresh the dashboard automatically.** Export Gold and rebuild `docs/index.html` on a schedule (for example with GitHub Actions), so the live page stays current without manual steps.
- **Add other platforms.** Spotify, TikTok and Apple Music data would show whether YouTube growth matches growth elsewhere.
