from googleapiclient.discovery import build

from utils.config import YOUTUBE_API_KEY
from utils.logger import get_logger

log = get_logger(__name__)


def get_client():
    return build("youtube", "v3", developerKey=YOUTUBE_API_KEY)


def _chunks(items, n=50):
    for i in range(0, len(items), n):
        yield items[i:i + n]


def extract_channels(youtube, channel_ids):
    items = []
    for batch in _chunks(channel_ids):
        res = youtube.channels().list(
            part="snippet,statistics,contentDetails", id=",".join(batch)
        ).execute(num_retries=3)
        items.extend(res.get("items", []))
    return items


def extract_video_ids(youtube, uploads_playlist_id):
    ids, token = [], None
    while True:
        res = youtube.playlistItems().list(
            part="contentDetails",
            playlistId=uploads_playlist_id,
            maxResults=50,
            pageToken=token,
        ).execute(num_retries=3)
        ids += [i["contentDetails"]["videoId"] for i in res.get("items", [])]
        token = res.get("nextPageToken")
        if not token:
            return ids


def extract_videos(youtube, video_ids):
    items = []
    for batch in _chunks(video_ids):
        res = youtube.videos().list(
            part="snippet,statistics,contentDetails", id=",".join(batch)
        ).execute(num_retries=3)
        items.extend(res.get("items", []))
    return items