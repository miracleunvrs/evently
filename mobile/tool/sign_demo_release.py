#!/usr/bin/env python3
"""Sign CI-produced DEMO release binaries locally; never upload the key.

Usage: python3 tool/sign_demo_release.py build/delivery/unsigned
The input directory is the extracted evently-unsigned-demo-release artifact.
"""
import hashlib
import json
import os
from pathlib import Path
import secrets
import shutil
import subprocess
import sys
import zipfile

from check_android_elf import inspect_archive


def run(arguments, environment):
    result = subprocess.run(arguments, env=environment, capture_output=True, text=True)
    if result.returncode:
        # Tool arguments contain environment-variable names, never passwords.
        raise RuntimeError(f'{Path(arguments[0]).name} failed: {result.stderr[-1500:]}')
    return result.stdout


def main():
    project = Path(__file__).resolve().parents[1]
    source = Path(sys.argv[1]).resolve() if len(sys.argv) == 2 else None
    if source is None or not source.is_dir():
        raise SystemExit(__doc__)
    bundles, apks = sorted(source.rglob('*.aab')), sorted(source.rglob('*.apk'))
    if len(bundles) != 1 or len(apks) != 1:
        raise SystemExit('Expected exactly one unsigned demo AAB and APK.')

    failures = []
    for archive in (bundles[0], apks[0]):
        try:
            _, failed = inspect_archive(archive)
        except (ValueError, zipfile.BadZipFile) as error:
            raise SystemExit(f'Invalid release archive {archive.name}: {error}') from error
        failures.extend(f'{archive.name}: {library}' for library in failed)
    if failures:
        raise SystemExit('64-bit ELF PT_LOAD alignment below 16 KiB:\n' + '\n'.join(failures))

    java = Path(os.environ.get('JAVA_HOME',
        '/Applications/Android Studio.app/Contents/jbr/Contents/Home'))
    keytool, jarsigner = java / 'bin/keytool', java / 'bin/jarsigner'
    if not keytool.exists() or not jarsigner.exists():
        raise SystemExit('Set JAVA_HOME to a JDK with keytool and jarsigner.')
    sdk = os.environ.get('ANDROID_HOME')
    if not sdk:
        local = project / 'android/local.properties'
        if local.exists():
            sdk = next((s.split('=', 1)[1] for s in local.read_text().splitlines()
                        if s.startswith('sdk.dir=')), None)
    tools = sorted((Path(sdk) / 'build-tools').glob('*/apksigner')) if sdk else []
    if not tools:
        raise SystemExit('Android SDK build-tools/apksigner is required.')
    apksigner = tools[-1]
    android = project / 'android'
    key, properties = android / 'upload-keystore.jks', android / 'key.properties'
    environment = os.environ.copy()
    environment['JAVA_HOME'] = str(java)
    if not properties.exists():
        if key.exists():
            raise SystemExit('A key already exists without key.properties; refusing to overwrite.')
        password = secrets.token_urlsafe(36)
        environment['EVENTLY_RELEASE_STORE_PASSWORD'] = password
        previous_umask = os.umask(0o077)
        try:
            run([str(keytool), '-genkeypair', '-alias', 'upload', '-keyalg', 'RSA',
                 '-keysize', '4096', '-validity', '10000', '-dname', 'CN=Evently',
                 '-keystore', str(key), '-storetype', 'PKCS12',
                 '-storepass:env', 'EVENTLY_RELEASE_STORE_PASSWORD',
                 '-keypass:env', 'EVENTLY_RELEASE_STORE_PASSWORD'], environment)
            with properties.open('x') as file:
                file.write(f'storePassword={password}\nkeyPassword={password}\n'
                           'keyAlias=upload\nstoreFile=upload-keystore.jks\n')
            key.chmod(0o600)
            properties.chmod(0o600)
        finally:
            os.umask(previous_umask)

    settings = dict(line.split('=', 1) for line in properties.read_text().splitlines()
                    if '=' in line and not line.startswith('#'))
    required = ('storePassword', 'keyPassword', 'keyAlias', 'storeFile')
    if not all(settings.get(name) for name in required):
        raise SystemExit('Incomplete key.properties; refusing to replace existing credentials.')
    key = (android / settings['storeFile']).resolve()
    environment['EVENTLY_RELEASE_STORE_PASSWORD'] = settings['storePassword']
    environment['EVENTLY_RELEASE_KEY_PASSWORD'] = settings['keyPassword']
    destination = project / 'build/delivery/signed'
    destination.mkdir(parents=True, exist_ok=True)
    bundle, apk = destination / 'evently-demo-release.aab', destination / 'evently-demo-release.apk'
    shutil.copyfile(bundles[0], bundle)
    run([str(jarsigner), '-keystore', str(key),
         '-storepass:env', 'EVENTLY_RELEASE_STORE_PASSWORD',
         '-keypass:env', 'EVENTLY_RELEASE_KEY_PASSWORD',
         '-sigalg', 'SHA256withRSA', '-digestalg', 'SHA-256',
         str(bundle), settings['keyAlias']], environment)
    run([str(jarsigner), '-verify', str(bundle)], environment)
    with zipfile.ZipFile(bundle) as archive:
        if not any(name.upper().endswith('.RSA') and name.startswith('META-INF/')
                   for name in archive.namelist()):
            raise RuntimeError('Signed AAB has no certificate signature block.')
    run([str(apksigner), 'sign', '--ks', str(key), '--ks-key-alias', settings['keyAlias'],
         '--ks-pass', 'env:EVENTLY_RELEASE_STORE_PASSWORD',
         '--key-pass', 'env:EVENTLY_RELEASE_KEY_PASSWORD',
         '--out', str(apk), str(apks[0])], environment)
    verification = run([str(apksigner), 'verify', '--verbose', '--print-certs', str(apk)], environment)
    (destination / 'signature-verification.txt').write_text(verification)
    (destination / 'release-manifest.json').write_text(json.dumps({
        'variant': 'DEMO_MODE=true; release; obfuscated; not published',
        'key_alias': settings['keyAlias'],
        'files': {file.name: hashlib.sha256(file.read_bytes()).hexdigest()
                  for file in (bundle, apk)},
        'symbols': 'Keep the build/symbols files from the same CI artifact.',
    }, indent=2) + '\n')
    print(f'Signed demo AAB/APK verified: {destination}')
    print('Back up android/key.properties and the upload keystore privately. Do not commit them.')


if __name__ == '__main__':
    main()
