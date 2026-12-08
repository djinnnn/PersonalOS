#!/usr/bin/env bash
# Optional local fallback when Homebrew is unavailable. No global installation.
set -euo pipefail
cd "$(dirname "$0")/.."
version=2.49.0
checksum=ae5598b33a19ad1e23e775d6648f97375c3529c970905f489358a21055b65e53
mkdir -p .build/tools
curl -fLsS --connect-timeout 10 --max-time 120 \
  "https://github.com/yonaskolb/XcodeGen/releases/download/$version/xcodegen.zip" \
  -o .build/tools/xcodegen.zip
actual=$(shasum -a 256 .build/tools/xcodegen.zip | cut -d ' ' -f 1)
if [[ "$actual" != "$checksum" ]]; then
  echo 'XcodeGen checksum mismatch; refusing to install.' >&2
  exit 1
fi
unzip -oq .build/tools/xcodegen.zip -d .build/tools
chmod +x .build/tools/xcodegen/bin/xcodegen
.build/tools/xcodegen/bin/xcodegen --version
