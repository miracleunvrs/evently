#!/usr/bin/env python3
"""Collect verbatim notices from resolved Dart packages and current iOS sources.

Run after pub get and the iOS dependency resolution. This is an inventory,
not a legal compatibility classifier or a substitute for a release audit.
"""
import hashlib
import json
import re
from pathlib import Path
from urllib.parse import unquote, urlparse


def license_files(root):
    return sorted(p for p in root.iterdir() if p.is_file()
                  and p.name.upper().startswith(('LICENSE', 'LICENCE', 'COPYING', 'NOTICE')))


def collect():
    project = Path(__file__).resolve().parents[1]
    config = project / '.dart_tool/package_config.json'
    packages = json.loads(config.read_text())['packages']
    rows, notices, missing = [], [], []

    def add(name, version, files):
        if not files:
            missing.append(name)
            return
        sources = []
        for file in files:
            raw = file.read_bytes()
            sources.append({'file': file.name, 'sha256': hashlib.sha256(raw).hexdigest()})
            notices.append(f'{name} {version} — {file.name}\n' + '=' * 72
                           + '\n' + raw.decode('utf-8', errors='replace') + '\n')
        rows.append({'component': name, 'version': version, 'notices': sources})

    for package in sorted(packages, key=lambda p: p['name']):
        if package['name'] == 'evently_mobile':
            continue
        uri = package['rootUri']
        root = (Path(unquote(urlparse(uri).path)) if uri.startswith('file:')
                else (config.parent / uri).resolve())
        pubspec = root / 'pubspec.yaml'
        match = re.search(r'^version:\s*[\'\"]?([^\s\'\"]+)', pubspec.read_text(), re.M)
        files = license_files(root)
        # Flutter SDK packages share the SDK's root LICENSE.
        if not files and root.parent.name == 'packages' and (root.parent.parent / 'bin/flutter').exists():
            files = license_files(root.parent.parent)
        add('Dart: ' + package['name'], match[1] if match else 'SDK', files)

    checkouts = project / 'build/ios/SourcePackages/checkouts'
    if not checkouts.exists():
        raise SystemExit('Resolve iOS Swift packages before collecting native notices.')
    for root in sorted(checkouts.iterdir()):
        if root.is_dir():
            add('iOS SwiftPM: ' + root.name, 'resolved checkout', license_files(root))
    pods = project / 'ios/Pods/Target Support Files/Pods-Runner/Pods-Runner-acknowledgements.markdown'
    add('iOS CocoaPods acknowledgements', 'current install', [pods] if pods.exists() else [])
    if missing:
        raise SystemExit('Missing license texts: ' + ', '.join(missing))
    output = project / 'assets/licenses'
    output.mkdir(parents=True, exist_ok=True)
    (output / 'third_party.txt').write_text('\n'.join(notices))
    (project / 'docs/LICENSE_INVENTORY.json').write_text(
        json.dumps({'scope': 'resolved Dart packages (including dev/SDK) and iOS source notices',
                    'components': rows}, ensure_ascii=False, indent=2) + '\n')
    print(f'Collected {len(rows)} component notices; no missing license files in this scope.')


if __name__ == '__main__':
    collect()
