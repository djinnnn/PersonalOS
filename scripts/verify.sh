#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
(cd Core && swift test)
if [[ "${1:-}" == '--core-only' ]]; then
  echo 'Core tests only; native builds were explicitly skipped.'
  exit 0
fi
if ! command -v xcodebuild >/dev/null; then
  echo 'Apple SDK unavailable. Native verification incomplete; use --core-only for portable tests.' >&2
  exit 1
fi
xcodegen_bin=${XCODEGEN:-$(command -v xcodegen || true)}
if [[ -z "$xcodegen_bin" && -x .build/tools/xcodegen/bin/xcodegen ]]; then
  xcodegen_bin=.build/tools/xcodegen/bin/xcodegen
fi
if [[ -z "$xcodegen_bin" ]]; then
  echo 'XcodeGen missing: brew install xcodegen, or bash scripts/bootstrap-xcodegen.sh' >&2
  exit 1
fi
xcrun swiftc -frontend -parse -target arm64-apple-macosx14.0 -sdk "$(xcrun --sdk macosx --show-sdk-path)" Shared/*.swift
xcrun swiftc -frontend -parse -target arm64-apple-ios17.0 -sdk "$(xcrun --sdk iphoneos --show-sdk-path)" Shared/*.swift
"$xcodegen_bin" generate
# Keep app bundles outside iCloud Drive / File Provider managed source folders;
# FinderInfo attributes there can make Apple's codesign reject a valid build.
derived_data=${PERSONALOS_DERIVED_DATA:-$HOME/Library/Developer/Xcode/DerivedData/PersonalOS-Local}
xcodebuild -project PersonalOS.xcodeproj -scheme PersonalOSMac -configuration Debug -destination 'platform=macOS' -derivedDataPath "$derived_data" CODE_SIGN_IDENTITY=- build
xcodebuild -project PersonalOS.xcodeproj -scheme PersonalOSPhone -configuration Debug -destination 'generic/platform=iOS Simulator' -derivedDataPath "$derived_data" CODE_SIGNING_ALLOWED=NO build
xcodebuild -project PersonalOS.xcodeproj -scheme PersonalOSModelTests -configuration Debug -destination 'platform=macOS' -derivedDataPath "$derived_data" CODE_SIGN_IDENTITY=- test
