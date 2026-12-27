#!/bin/zsh
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

: "${DEVELOPER_ID_APPLICATION:?请设置 Developer ID Application 证书名称}"
: "${NOTARY_PROFILE:?请设置 notarytool Keychain Profile 名称}"
: "${DEVELOPMENT_TEAM:?请设置 Apple Developer Team ID}"
[[ -f Config/Local.xcconfig ]] || {
    print -u2 "正式发布前请填写 Config/Local.xcconfig。"
    exit 1
}

zsh scripts/generate-project.sh
mkdir -p dist/updates

xcodebuild \
    -project CheckToken.xcodeproj \
    -scheme CheckToken \
    -configuration Release \
    -destination 'generic/platform=macOS' \
    -archivePath "$root/dist/CheckToken.xcarchive" \
    ARCHS='arm64 x86_64' \
    ONLY_ACTIVE_ARCH=NO \
    DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" \
    CODE_SIGN_IDENTITY="$DEVELOPER_ID_APPLICATION" \
    archive

app="$root/dist/CheckToken.xcarchive/Products/Applications/CheckToken.app"
version="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")"
feed_url="$(/usr/libexec/PlistBuddy -c 'Print SUFeedURL' "$app/Contents/Info.plist")"
public_key="$(/usr/libexec/PlistBuddy -c 'Print SUPublicEDKey' "$app/Contents/Info.plist")"
[[ "$feed_url" == https://* && -n "$public_key" ]] || {
    print -u2 "发布包缺少 Sparkle HTTPS 更新源或公钥。"
    exit 1
}

codesign --verify --deep --strict --verbose=2 "$app"
architectures="$(xcrun lipo -archs "$app/Contents/MacOS/CheckToken")"
[[ "$architectures" == *arm64* && "$architectures" == *x86_64* ]] || {
    print -u2 "发布包缺少 arm64 或 x86_64 架构：$architectures"
    exit 1
}

notary_zip="$root/dist/CheckToken-notary.zip"
ditto -c -k --keepParent "$app" "$notary_zip"
xcrun notarytool submit "$notary_zip" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$app"
xcrun stapler validate "$app"

update_zip="$root/dist/updates/CheckToken-$version.zip"
ditto -c -k --keepParent "$app" "$update_zip"
dmg="$root/dist/CheckToken-$version.dmg"
staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
ditto "$app" "$staging/CheckToken.app"
ln -s /Applications "$staging/Applications"
hdiutil create -volname CheckToken -srcfolder "$staging" -ov -format UDZO "$dmg"
xcrun notarytool submit "$dmg" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$dmg"
xcrun stapler validate "$dmg"
spctl --assess --type execute --verbose=4 "$app"

print "发布文件：$update_zip"
print "发布文件：$dmg"
if [[ -n "${SPARKLE_GENERATE_APPCAST:-}" ]]; then
    : "${SPARKLE_DOWNLOAD_URL_PREFIX:?请设置 GitHub Releases 更新 ZIP 的 HTTPS URL 前缀}"
    "$SPARKLE_GENERATE_APPCAST" \
        --download-url-prefix "$SPARKLE_DOWNLOAD_URL_PREFIX" \
        "$root/dist/updates"
    print "更新清单：$root/dist/updates/appcast.xml"
else
    print "下一步：使用 Sparkle generate_appcast 签名更新 ZIP 并发布 appcast.xml。"
fi

