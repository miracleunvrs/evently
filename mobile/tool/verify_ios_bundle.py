#!/usr/bin/env python3
"""Reject stale simulator bundles before installing or starting a log reader."""
from pathlib import Path
import plistlib
import re
import subprocess
import sys


def verify_manifest(info):
    configurations = info.get('UIApplicationSceneManifest', {}).get(
        'UISceneConfigurations', {}).get('UIWindowSceneSessionRoleApplication', [])
    if not any(scene.get('UISceneDelegateClassName') for scene in configurations):
        raise RuntimeError('Готовый Runner.app не содержит UIScene. Старая сборка не будет запущена.')
    if info.get('CFBundleIdentifier') != 'kz.evently.eventlyMobile':
        raise RuntimeError('В Runner.app указан неожиданный bundle identifier.')


def engine_ids(binary):
    output = subprocess.check_output(['dwarfdump', '--uuid', str(binary)], text=True)
    return {(uuid.upper(), architecture) for uuid, architecture in
            re.findall(r'UUID: ([0-9A-Fa-f-]+) \(([^)]+)\)', output)}


def verify_engine(actual, expected):
    if not actual or not actual.issubset(expected):
        raise RuntimeError('Runner.app содержит другой Flutter Engine. Требуется новая сборка.')


def verify_bundle(bundle, sdk):
    with (bundle / 'Info.plist').open('rb') as source:
        verify_manifest(plistlib.load(source))
    actual = bundle / 'Frameworks/Flutter.framework/Flutter'
    expected = sdk / 'bin/cache/artifacts/engine/ios/Flutter.xcframework/ios-arm64_x86_64-simulator/Flutter.framework/Flutter'
    verify_engine(engine_ids(actual), engine_ids(expected))


if __name__ == '__main__':
    try:
        verify_bundle(Path(sys.argv[1]), Path(sys.argv[2]))
        print('Runner.app проверен: UIScene и закреплённый Flutter Engine.')
    except (OSError, RuntimeError, subprocess.CalledProcessError, IndexError) as error:
        print(f'Проверка нативной сборки не пройдена: {error}', file=sys.stderr)
        sys.exit(1)
