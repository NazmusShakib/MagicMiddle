#!/bin/bash
set -euo pipefail
project_root="$(cd "$(dirname "$0")/.." && pwd)"
build_root="$project_root/build"
xcodebuild -project "$project_root/MagicMiddle.xcodeproj" \
  -scheme MagicMiddle -configuration Release \
  -derivedDataPath "$build_root/DerivedData" \
  CONFIGURATION_BUILD_DIR="$build_root/release" CODE_SIGNING_ALLOWED=NO build
codesign --force --sign - "$build_root/release/Magic Middle.app"
codesign --verify --deep --strict --verbose=2 "$build_root/release/Magic Middle.app"
printf '\nBuilt: %s\n' "$build_root/release/Magic Middle.app"
