#!/usr/bin/env bash
# 独立包检查入口；由调用方选择 SDK，不修改宿主工具链。
set -euo pipefail
PACKAGE_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
GLASS_FLUTTER_BIN="${FLUTTER_BIN:-flutter}"
cd "$PACKAGE_ROOT"
"$GLASS_FLUTTER_BIN" pub get
"$GLASS_FLUTTER_BIN" analyze --no-pub
"$GLASS_FLUTTER_BIN" test --no-pub
if [[ "${1:-}" == "--web" ]]; then
  cd example
  "$GLASS_FLUTTER_BIN" pub get
  "$GLASS_FLUTTER_BIN" test --no-pub
  "$GLASS_FLUTTER_BIN" build web --release --no-pub
fi
