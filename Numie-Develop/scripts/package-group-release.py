#!/usr/bin/env python3
"""Package source + built admin only. No credentials, runtime data or App binaries."""
from pathlib import Path
import argparse, hashlib, json, re, shutil, tarfile, tempfile
from datetime import datetime, timezone

root = Path(__file__).resolve().parents[2]
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--output', type=Path, default=Path('/tmp/numie-feedback-release-20261216.tgz'))
args=parser.parse_args()
output=args.output
built_at=datetime.now(timezone.utc).isoformat()
schema=int(re.search(r'SCHEMA_VERSION = (\d+)', (root/'Numie-Node/src/numie/database.js').read_text()).group(1))
with tempfile.TemporaryDirectory(prefix='numie-group-release-') as directory:
    stage = Path(directory)
    for name in ['src', 'assets']:
        shutil.copytree(root / 'Numie-Node' / name, stage / 'backend' / name, ignore=shutil.ignore_patterns('.DS_Store', '._*'))
    for name in ['package.json', 'package-lock.json']:
        shutil.copy2(root / 'Numie-Node' / name, stage / 'backend' / name)
    shutil.copytree(root / 'Numie-Admin/dist', stage / 'admin' / 'dist', ignore=shutil.ignore_patterns('.DS_Store', '._*'))
    shutil.copytree(root / 'Numie-App/Numie/NativeResources/Media', stage / 'app-assets', ignore=shutil.ignore_patterns('.DS_Store', '._*'))
    manifest = {'schemaVersion': schema, 'builtAt': built_at, 'deploymentStatus': 'candidate; see deployment record for activation status', 'files': {}}
    for path in sorted(stage.rglob('*')):
        if not path.is_file():
            continue
        relative = path.relative_to(stage).as_posix()
        assert not any(part in {'private', 'node_modules', 'data', '.git', 'test'} for part in path.relative_to(stage).parts)
        assert not path.name.startswith('.env') and path.suffix not in {'.pem', '.key', '.p8', '.p12', '.sqlite'}
        manifest['files'][relative] = hashlib.sha256(path.read_bytes()).hexdigest()
    (stage / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    with tarfile.open(output, 'w:gz') as archive:
        for name in ['backend', 'admin', 'app-assets', 'manifest.json']:
            archive.add(stage / name, arcname=name)
print(json.dumps({'archive': str(output), 'sha256': hashlib.sha256(output.read_bytes()).hexdigest(), 'files': len(manifest['files'])}))
