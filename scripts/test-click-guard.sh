#!/bin/bash
set -euo pipefail
project_root="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$project_root/build/tests"
{
  printf 'import Cocoa\n'
  sed -n '/^struct ClickMotionGuard {/,/^final class MouseSpeed {/p' "$project_root/Source/PointerSettings.swift" | sed '$d'
  cat "$project_root/Tests/ClickMotionGuardChecks.swift"
} > "$project_root/build/tests/ClickMotionGuard.swift"
swift -module-cache-path "$project_root/build/tests/ModuleCache" "$project_root/build/tests/ClickMotionGuard.swift"
