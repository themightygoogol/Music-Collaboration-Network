
import json
import time
from pathlib import Path

import requests

BASE_URL = "https://musicbrainz.org/ws/2"

session = requests.Session()
session.headers.update({
    "User-Agent": "COSC421MusicNetwork/0.1 (forest.g.lee@gmail.com)"
})

def get_musicbrainz(endpoint, params):
    response = session.get(
        f"{BASE_URL}/{endpoint}",
        params={**params, "fmt": "json"},
        timeout=30
    )
    response.raise_for_status()
    time.sleep(1.2)
    return response.json()


# Search for one artist
result = get_musicbrainz("artist", {
    "query": 'artist:"Young Thug"',
    "limit": 10
})

for artist in result["artists"]:
    print(artist["name"], artist["id"])

# Choose the best matching artist from the results
artist = next(
    a for a in result["artists"]
    if a["name"].lower() == "young thug"
)

artist_id = artist["id"]

# Retrieve a first page of recordings credited to that artist
recordings = get_musicbrainz("recording", {
    "artist": artist_id,
    "inc": "artist-credits",
    "limit": 100,
    "offset": 0
})

Path("data/raw/musicbrainz").mkdir(
    parents=True, exist_ok=True
)

with open(
    "data/raw/musicbrainz/test_recordings.json",
    "w"
) as f:
    json.dump(recordings, f, indent=2)

print("Total matching recordings:",
      recordings.get("recording-count"))

print("Downloaded this page:",
      len(recordings.get("recordings", [])))
