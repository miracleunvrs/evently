#!/usr/bin/env python3
"""Project-pinned official Flutter SDK for Xcode 27 / UIScene support."""
import hashlib
from pathlib import Path
import platform
import subprocess
import sys
import urllib.request

VERSION = '3.50.2'
ARCHIVE_SHA256 = 'b68ccf5b6632f71ab0c8c7071e9e5017880933a311c164a51c7d03719f7d9578'
ARCHIVE_URL = f'https://storage.googleapis.com/flutter_infra_release/releases/stable/macos/flutter_macos_arm64_{VERSION}-stable.zip'


def verify_archive(path, expected=ARCHIVE_SHA256):
    digest = hashlib.sha256()
    with Path(path).open('rb') as archive:
        for chunk in iter(lambda: archive.read(1024 * 1024), b''):
            digest.update(chunk)
    if digest.hexdigest() != expected:
        raise RuntimeError('Контрольная сумма Flutter SDK не совпала. Архив не будет запущен.')


def sdk_path():
    if platform.system() != 'Darwin' or platform.machine() != 'arm64':
        raise RuntimeError('Этот launcher настроен для macOS Apple Silicon.')
    root = Path(__file__).resolve().parents[1] / '.toolchains'
    installation = root / f'flutter-{VERSION}'
    sdk = installation / 'flutter'
    if (sdk / 'bin/flutter').is_file():
        return sdk
    root.mkdir(exist_ok=True)
    archive = root / f'flutter-{VERSION}.zip.part'
    print(f'Устанавливаю официальный Flutter {VERSION} для iOS 27 (несколько GB)…', file=sys.stderr, flush=True)
    with urllib.request.urlopen(ARCHIVE_URL, timeout=30) as response, archive.open('wb') as output:
        downloaded, reported = 0, 0
        for chunk in iter(lambda: response.read(1024 * 1024), b''):
            output.write(chunk)
            downloaded += len(chunk)
            if downloaded - reported >= 64 * 1024 * 1024:
                print(f'Flutter SDK: {downloaded // (1024 * 1024)} MB', file=sys.stderr, flush=True)
                reported = downloaded
    verify_archive(archive)
    staging = root / f'flutter-{VERSION}.extracting'
    subprocess.run(['/usr/bin/ditto', '-x', '-k', str(archive), str(staging)], check=True)
    if not (staging / 'flutter/bin/flutter').is_file():
        raise RuntimeError('Архив Flutter SDK не содержит ожидаемый исполняемый файл.')
    staging.rename(installation)
    archive.unlink()
    print(f'Flutter {VERSION} готов.', file=sys.stderr, flush=True)
    return sdk


if __name__ == '__main__':
    try:
        print(sdk_path())
    except (OSError, RuntimeError, subprocess.CalledProcessError) as error:
        print(f'Не удалось подготовить Flutter SDK: {error}', file=sys.stderr)
        sys.exit(1)
