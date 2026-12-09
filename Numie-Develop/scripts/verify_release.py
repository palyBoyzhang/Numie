#!/usr/bin/env python3
"""Read-only release preflight. Reports missing configuration without printing secrets."""
import argparse
import ipaddress
import json
import plistlib
import re
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--bundle', type=Path, required=True, help='Built Release Numie.app')
    parser.add_argument('--expected-bundle-id', default='com.numieapps.cn')
    parser.add_argument('--json', type=Path, help='Write the sanitized report')
    args = parser.parse_args()
    checks = []

    def check(name, passed, detail):
        checks.append(dict(check=name, passed=bool(passed), detail=detail))

    info = plistlib.loads((args.bundle / 'Info.plist').read_bytes())
    url = urlsplit(info.get('NumieAPIBaseURL', ''))
    host = url.hostname or ''
    public = bool(host) and host != 'localhost' and not host.endswith(('.local', '.invalid', '.example'))
    try:
        public = public and ipaddress.ip_address(host).is_global
    except ValueError:
        pass  # DNS resolution and TLS must also be tested against the actual deployment.
    check('api_https', url.scheme == 'https' and public and not url.username and not url.password,
          'Release API must use the deployed public HTTPS origin; no localhost or placeholder.')
    check('bundle_identity', info.get('CFBundleIdentifier') == args.expected_bundle_id,
          'App identity must agree with the confirmed App ID and App Store product ownership.')
    permission_keys = ['NSCameraUsageDescription', 'NSMicrophoneUsageDescription',
                       'NSPhotoLibraryUsageDescription', 'NSCalendarsUsageDescription',
                       'NSCalendarsWriteOnlyAccessUsageDescription']
    check('permission_descriptions', all(info.get(k, '').strip() for k in permission_keys),
          'Camera, microphone, photos and both supported calendar permission paths have descriptions.')
    manifest_path = args.bundle / 'PrivacyInfo.xcprivacy'
    privacy_ok = False
    if manifest_path.is_file():
        manifest = plistlib.loads(manifest_path.read_bytes())
        privacy_ok = (manifest.get('NSPrivacyTracking') is False
                      and isinstance(manifest.get('NSPrivacyAccessedAPITypes'), list)
                      and bool(manifest.get('NSPrivacyCollectedDataTypes')))
    check('privacy_manifest', privacy_ok, 'Bundle must contain the reviewed data inventory and API declarations.')
    icons = json.loads((ROOT / 'Numie-App/Numie/Assets.xcassets/AppIcon.appiconset/Contents.json').read_text())
    icon_dir = ROOT / 'Numie-App/Numie/Assets.xcassets/AppIcon.appiconset'
    check('app_icon', any(i.get('filename') and not i.get('appearances')
                         and (icon_dir / i['filename']).is_file() for i in icons['images']),
          'Provide the approved default App Store icon; an empty asset slot is not an icon.')
    settings = (ROOT / 'Numie-App/Numie/Features/Settings/NMSettingsViewController.m').read_text()
    check('store_review_destination', bool(re.search(r'apps\.apple\.com/app/id\d+.*action=write-review', settings)),
          'User-requested App Store review link still needs the numeric App Apple ID.')
    commerce = (ROOT / 'Numie-Node/src/numie/commerce.js').read_text()
    check('purchase_authenticity', "appleVerified:false" not in commerce,
          'Current client-reported purchase flow does not prove Apple payment authenticity; retained by request.')
    report = dict(ready=all(c['passed'] for c in checks), checks=checks,
                  manual=['Email login/registration and Sandbox StoreKit 1 on a signed device',
                          'Production email delivery and APNs',
                          'Backup restoration, HTTPS routing and process supervision',
                          'App Store privacy answers, content licenses and device accessibility review'])
    if args.json:
        args.json.parent.mkdir(parents=True, exist_ok=True)
        args.json.write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')
    for c in checks:
        print(('PASS' if c['passed'] else 'OPEN') + ': ' + c['check'] + ' — ' + c['detail'])
    print('READY' if report['ready'] else 'NOT READY: resolve open items and complete manual checks before submission')
    return 0 if report['ready'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
