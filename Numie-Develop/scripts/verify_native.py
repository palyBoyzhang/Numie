#!/usr/bin/env python3
"""Check native route coverage, resource integrity and absence of the retired App frontend."""
import argparse
import hashlib
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--bundle', type=Path, help='Additionally verify a built Numie.app')
    args = parser.parse_args()
    status = json.loads((ROOT / 'Numie-Develop/docs/native-migration-status.json').read_text())
    router = (ROOT / 'Numie-App/Numie/Navigation/NMRouter.m').read_text()
    mapped = set(re.findall(r'\[route isEqual:@"([^"]+)"\]', router))
    routes = {row['route'] for row in status['routes']}
    assert len(routes) == len(status['native_routes']) and routes <= mapped, f'Native routes missing: {routes - mapped}'
    for name in ['web', 'Numie-App/Numie/Web', 'Numie-App/Numie/NMWebViewController.h', 'Numie-App/Numie/NMWebViewController.m']:
        assert not (ROOT / name).exists(), f'Retired frontend remains: {name}'
    for path in (ROOT / 'Numie-App/Numie').rglob('*'):
        if path.suffix in {'.h', '.m'}:
            text = path.read_text()
            assert not re.search(r'WKWebView|WebKit/|NMWebViewController|Web/assets/', text), str(path)
            if path.name != 'NMContentScrollView.m':
                assert not re.search(r'\b(?:UIScrollView|UITableView|UICollectionView)\.new|\[(?:UIScrollView|UITableView|UICollectionView) alloc\]', text), f'Use shared touch-cancelling scroll containers: {path}'
    manifest = json.loads((ROOT / 'Numie-Develop/scripts/media-manifest.json').read_text())
    assets = manifest['assets']
    assert len(assets) == 36 and len({a['path'] for a in assets}) == 36
    roots = [ROOT / 'Numie-App/Numie/NativeResources']
    if args.bundle:
        roots.append(args.bundle / 'NativeResources')
        assert not list(args.bundle.rglob('media-manifest.json')), 'Development media manifest must not be bundled'
        for path in args.bundle.rglob('*'):
            assert path.suffix not in {'.html', '.js', '.css', '.woff', '.woff2'}, f'Web payload in app: {path}'
        assert not (args.bundle / 'Web').exists()
        assert not list(args.bundle.rglob('*.storekit')), 'StoreKit test configuration must not be bundled'
        assert not list(args.bundle.rglob('*.md')), 'Development Markdown must not be bundled'
    for directory in roots:
        for filename in ['terms-of-service', 'privacy-policy']:
            text = (directory / 'Legal' / (filename + '.txt')).read_text()
            assert 'Effective Date: December 7, 2026' in text
            assert 'numieSupport@gmail.com' in text
            assert len(re.findall(r'^## \d+\.', text, re.M)) == 10
            if args.bundle:
                assert text == (ROOT / 'Numie-App/Numie/NativeResources/Legal' / (filename + '.txt')).read_text()
        for asset in assets:
            data = (directory / 'Media' / asset['path']).read_bytes()
            assert len(data) == asset['bytes'] and hashlib.sha256(data).hexdigest() == asset['sha256'], asset['path']
    print(f'Native-only check passed: {len(routes)} routes, {len(assets)} original media files' +
          ('; built app contains no HTML/JS/CSS/Web directory' if args.bundle else ''))


if __name__ == '__main__':
    main()
