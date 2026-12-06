#!/bin/zsh
set -e
set -o pipefail
export CI=true
export PATH="/Users/ruslan/development/flutter/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
cd "${0:A:h}/.."
evently_launch_log="$PWD/mobile/evently-startup.log"
exec > >(tee "$evently_launch_log") 2>&1
evently_launch_stage='Docker Desktop'
trap 'evently_exit_code=$?; if (( evently_exit_code != 0 )); then print -u2 "Evently failed at: $evently_launch_stage (exit $evently_exit_code). Log: $evently_launch_log"; fi' EXIT
echo 'Starting Evently API...'
python3 mobile/tool/ensure_docker.py
evently_launch_stage='API readiness'
docker compose up -d --wait --wait-timeout 180 db api
cd mobile
evently_launch_stage='Flutter SDK for iOS 27'
evently_flutter_sdk="$(python3 tool/flutter_sdk.py)"
export PATH="$evently_flutter_sdk/bin:$PATH"
evently_launch_stage='Flutter dependencies'
echo 'Preparing the native Flutter iPhone app...'
flutter --suppress-analytics pub get
evently_launch_stage='iPhone Simulator'
simulator_id="$(python3 tool/ios_simulator.py)"
evently_launch_stage='native iOS build'
echo 'Building Evently before starting simulator log monitoring...'
flutter --suppress-analytics build ios --simulator --debug --no-pub --dart-define=FIREBASE_ENABLED=true --dart-define=API_BASE_URL=http://localhost:8000
evently_app_bundle="$PWD/build/ios/iphonesimulator/Runner.app"
evently_launch_stage='native bundle verification'
python3 tool/verify_ios_bundle.py "$evently_app_bundle" "$evently_flutter_sdk"
evently_launch_stage='native app installation'
xcrun simctl install "$simulator_id" "$evently_app_bundle"
evently_launch_stage='native app launch'
flutter --suppress-analytics run -d "$simulator_id" --no-pub --use-application-binary="$evently_app_bundle" --dart-define=FIREBASE_ENABLED=true --dart-define=API_BASE_URL=http://localhost:8000
