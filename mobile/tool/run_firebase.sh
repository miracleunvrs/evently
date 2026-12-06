#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
docker compose up -d db api
cd mobile
flutter pub get
flutter run -d chrome --web-port=5174 --dart-define=FIREBASE_ENABLED=true --dart-define=API_BASE_URL=http://localhost:8000
