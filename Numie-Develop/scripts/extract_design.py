#!/usr/bin/env python3
"""Extract the original media used by UIKit directly into the native resource bundle."""
import argparse
import base64
import hashlib
import json
import re
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MEDIA = ([f"numie/cover-{i:02}.webp" for i in range(1, 16)]
         + [f"numie/portrait-{i:02}.webp" for i in range(1, 19)]
         + ["numie/coin-star.png", "meetup/welcome.webp", "meetup/empty-events.webp"])


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("archive", type=Path)
    args = parser.parse_args()
    with zipfile.ZipFile(args.archive) as archive:
        html = archive.read(next(n for n in archive.namelist() if n.endswith('.html'))).decode()
    payload = json.loads(re.search(r'const payload = (.*?);\s*\n', html).group(1))
    source = {key.lstrip('/').removeprefix('assets/'): value for key, value in payload['assets'].items()}
    missing = set(MEDIA) - source.keys()
    if missing:
        raise ValueError(f"Missing original media: {sorted(missing)}")
    # Validate every source before changing any resource.
    decoded = {path: base64.b64decode(source[path].split(',', 1)[1], validate=True) for path in MEDIA}
    manifest = []
    for relative, data in decoded.items():
        target = ROOT / 'Numie-App/Numie/NativeResources/Media' / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
        manifest.append({'path': relative, 'bytes': len(data), 'sha256': hashlib.sha256(data).hexdigest()})
    (ROOT / 'Numie-Develop/scripts/media-manifest.json').write_text(
        json.dumps({'source': args.archive.name, 'assets': manifest}, indent=2) + '\n')
    print(f'Extracted {len(manifest)} original native media files')


if __name__ == '__main__':
    main()
