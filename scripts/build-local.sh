#!/bin/zsh
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

if ! xcodebuild -version >/dev/null 2>&1; then
    print -u2 "需要完整 Xcode；当前 Command Line Tools 无法构建 App 和 Widget。"
    exit 1
fi

if [[ "${SKIP_GENERATE:-0}" != "1" ]]; then
    zsh scripts/generate-project.sh
fi
xcodebuild \
    -project CheckToken.xcodeproj \
    -scheme CheckToken \
    -configuration Release \
    -destination 'generic/platform=macOS' \
    -derivedDataPath DerivedData \
    ARCHS='arm64 x86_64' \
    ONLY_ACTIVE_ARCH=NO \
    CODE_SIGNING_ALLOWED=NO \
    build

app="DerivedData/Build/Products/Release/CheckToken.app"
xcrun lipo -archs "$app/Contents/MacOS/CheckToken"
print "本地构建完成：$root/$app"

