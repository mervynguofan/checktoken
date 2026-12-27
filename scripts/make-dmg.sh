#!/bin/zsh
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

app="${1:-DerivedData/Build/Products/Release/CheckToken.app}"
[[ -d "$app" ]] || {
    print -u2 "找不到应用包：$app"
    print -u2 "先运行 zsh scripts/build-local.sh 或 zsh scripts/release.sh。"
    exit 1
}

if [[ "${SKIP_SIGN:-0}" != "1" ]]; then
    if [[ -z "${SIGN_IDENTITY:-}" ]]; then
        # 优先使用带 Team ID 的开发证书：ad-hoc 签名会让小组件扩展读不到 App Group
        detected="$(security find-identity -v -p codesigning 2>/dev/null | rg '"Apple Development' | head -1 | sed -E 's/.*"([^"]+)".*/\1/')"
        if [[ -n "$detected" ]]; then
            export SIGN_IDENTITY="$detected"
        fi
    fi
    zsh "$root/scripts/sign-local.sh" "$app"
fi

version="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")"
build="$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$app/Contents/Info.plist")"
out_dir="$root/dist"
dmg="$out_dir/CheckToken-$version.dmg"
mkdir -p "$out_dir"

staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
ditto "$app" "$staging/CheckToken.app"
ln -s /Applications "$staging/Applications"

rm -f "$dmg"
hdiutil create -volname "CheckToken $version" -srcfolder "$staging" -ov -format UDZO "$dmg" >/dev/null

print "应用包已用 ${SIGN_IDENTITY:--}（ad-hoc）签名，小组件扩展可正常加载。"
print "正式分发请用 zsh scripts/release.sh 生成 Developer ID 签名并经过 Apple 公证的 DMG。"

print "DMG：$dmg"
