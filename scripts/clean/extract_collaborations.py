import csv
import itertools
import json
from pathlib import Path

INPUT = Path('test_recordings.json')
OUT = Path('data/processed')
OUT.mkdir(parents=True, exist_ok=True)

with INPUT.open(encoding='utf-8') as f:
    payload = json.load(f)

artists = {}
recordings = []
collaborations = []
for r in payload.get('recordings', []):
    date = r.get('first-release-date', '') or ''
    year = int(date[:4]) if len(date) >= 4 and date[:4].isdigit() else None
    if year is None or not 1996 <= year <= 2025:
        continue
    credited = {}
    for item in r.get('artist-credit', []):
        artist = item.get('artist', {})
        aid = artist.get('id')
        if not aid or artist.get('type') == 'Other':
            continue
        credited[aid] = artist
        artists[aid] = {
            'artist_mbid': aid,
            'name': artist.get('name', ''),
            'type': artist.get('type', ''),
            'country': artist.get('country') or '',
        }
    recordings.append({
        'recording_mbid': r['id'],
        'title': r.get('title', ''),
        'first_release_date': date,
        'date_precision': {4:'year', 7:'month', 10:'day'}.get(len(date), 'other'),
        'disambiguation': r.get('disambiguation', ''),
        'artist_count': len(credited),
    })
    for source, target in itertools.combinations(sorted(credited), 2):
        collaborations.append({
            'source': source,
            'target': target,
            'recording_mbid': r['id'],
            'year': year,
        })

def write_csv(filename, rows, headers):
    with (OUT / filename).open('w', encoding='utf-8', newline='') as f:
        writer = csv.DictWriter(f, fieldnames=headers)
        writer.writeheader()
        writer.writerows(rows)

write_csv('artists.csv', sorted(artists.values(), key=lambda x: x['artist_mbid']),
          ['artist_mbid','name','type','country'])
write_csv('recordings.csv', recordings,
          ['recording_mbid','title','first_release_date','date_precision','disambiguation','artist_count'])
write_csv('collaborations.csv', collaborations,
          ['source','target','recording_mbid','year'])
print(f'Exported {len(artists)} artists, {len(recordings)} recordings, {len(collaborations)} collaboration edges.')
