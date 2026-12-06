#!/usr/bin/env python3
"""Start the existing Docker Desktop installation from the user's launcher."""
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import time


def daemon_ready():
    try:
        return subprocess.run(
            ['docker', 'info', '--format', '{{.ServerVersion}}'],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            timeout=5, check=False,
        ).returncode == 0
    except subprocess.TimeoutExpired:
        return False


def start_desktop():
    # Preserve the selected Docker context and any explicit remote daemon.
    host = os.environ.get('DOCKER_HOST', '')
    if host and not host.startswith('unix://'):
        raise RuntimeError('Настроенный удалённый Docker недоступен. Проверьте DOCKER_HOST.')
    app = Path('/Applications/Docker.app')
    if platform.system() != 'Darwin' or not app.is_dir():
        raise RuntimeError('Запустите Docker Desktop и повторите запуск Evently.')
    print('Docker не запущен. Открываю Docker Desktop; ожидаю готовности…', flush=True)
    subprocess.run(['open', str(app)], check=True)


def ensure_ready(ready=daemon_ready, start=start_desktop,
                 now=time.monotonic, pause=time.sleep, timeout=120):
    if ready():
        return
    start()
    deadline = now() + timeout
    while now() < deadline:
        if ready():
            print('Docker готов.', flush=True)
            return
        pause(2)
    raise RuntimeError(
        'Docker Desktop не стал готов за 120 секунд. '
        'Проверьте его окно и повторите запуск. Данные и контейнеры не удалялись.')


def main():
    if shutil.which('docker') is None:
        raise RuntimeError('Команда docker не найдена. Откройте установленный Docker Desktop и проверьте установку CLI.')
    ensure_ready()


if __name__ == '__main__':
    try:
        main()
    except (RuntimeError, OSError, subprocess.CalledProcessError) as error:
        print(f'Не удалось подготовить Docker: {error}', file=sys.stderr)
        sys.exit(1)
