#!/usr/bin/env python3
"""Select or create an iPhone simulator; run from the user's normal terminal."""
import json
import platform
import os
from pathlib import Path
import subprocess
import sys


def command(*args):
    subprocess.run(args, check=True, stdout=sys.stderr)


def read_json(*args):
    return json.loads(subprocess.check_output(args, text=True))


def find_simulator_app(developer_dir):
    developer = Path(developer_dir)
    if developer.suffix == '.app':
        developer = developer / 'Contents' / 'Developer'
    candidates = [
        developer / 'Applications' / 'Simulator.app',
        developer.parent / 'Applications' / 'Simulator.app',
        developer.parent / 'Applications' / 'DeviceHub.app',
    ]
    for candidate in candidates:
        if candidate.is_dir():
            return candidate
    raise RuntimeError(
        f'Neither Simulator.app nor DeviceHub.app was found in {developer}. '
        'Open the selected Xcode once and complete its component installation.'
    )


def selected_simulator_app():
    developer = os.environ.get('DEVELOPER_DIR')
    if not developer:
        developer = subprocess.check_output(['xcode-select', '-p'], text=True).strip()
    return find_simulator_app(developer)


def ios_runtimes():
    runtimes = read_json('xcrun', 'simctl', 'list', 'runtimes', '--json')['runtimes']
    return sorted(
        [r for r in runtimes if r.get('isAvailable')
         and '.iOS-' in r.get('identifier', '')],
        key=lambda r: tuple(int(part) for part in r['version'].split('.')),
        reverse=True,
    )


def main():
    simulator_app = selected_simulator_app()
    runtimes = ios_runtimes()
    if not runtimes:
        print('Installing an official iOS Simulator runtime. This may take several GB and several minutes.', file=sys.stderr)
        command('xcodebuild', '-downloadPlatform', 'iOS', '-architectureVariant',
                'arm64' if platform.machine() == 'arm64' else 'universal')
        runtimes = ios_runtimes()
    if not runtimes:
        raise RuntimeError('Install an iOS Simulator runtime in Xcode, then run this launcher again.')

    devices = read_json('xcrun', 'simctl', 'list', 'devices', 'available', '--json')['devices']
    iphones = [device for runtime in runtimes
               for device in devices.get(runtime['identifier'], [])
               if device['name'].startswith(('iPhone', 'Evently iPhone'))]
    selected = next((device for device in iphones if device['state'] == 'Booted'), None)
    if selected is None:
        newest = [d for d in devices.get(runtimes[0]['identifier'], [])
                  if d['name'].startswith(('iPhone', 'Evently iPhone'))]
        selected = next((d for d in newest if d['name'] == 'Evently iPhone'), None)
        selected = selected or next(iter(newest), None)
    if selected is None:
        types = read_json('xcrun', 'simctl', 'list', 'devicetypes', '--json')['devicetypes']
        phones = [t for t in types if t['name'].startswith('iPhone')]
        if not phones:
            raise RuntimeError('Xcode has no iPhone device type. Check the Xcode installation.')
        device_type = next((t for name in ['iPhone 17 Pro', 'iPhone 16 Pro', 'iPhone 15 Pro']
                            for t in phones if t['name'] == name), phones[0])
        udid = subprocess.check_output(
            ['xcrun', 'simctl', 'create', 'Evently iPhone', device_type['identifier'], runtimes[0]['identifier']],
            text=True,
        ).strip()
        selected = {'name': 'Evently iPhone', 'udid': udid, 'state': 'Shutdown'}
    if selected['state'] not in ('Booted', 'Booting'):
        command('xcrun', 'simctl', 'boot', selected['udid'])
    if simulator_app.name == 'DeviceHub.app':
        command('open', '-a', str(simulator_app))
    else:
        command('open', '-a', str(simulator_app), '--args', '-CurrentDeviceUDID', selected['udid'])
    command('xcrun', 'simctl', 'bootstatus', selected['udid'], '-b')
    print(f"Using {selected['name']}", file=sys.stderr)
    print(selected['udid'])


if __name__ == '__main__':
    try:
        main()
    except (subprocess.CalledProcessError, RuntimeError, ValueError, KeyError, OSError) as error:
        print(f'iPhone Simulator setup failed: {error}', file=sys.stderr)
        sys.exit(1)
