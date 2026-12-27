#!/bin/zsh
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
app="${1:-$root/DerivedData/Build/Products/Release/CheckToken.app}"
identity="${SIGN_IDENTITY:--}"
[[ -d "$app" ]] || { print -u2 "找不到应用包：$app"; exit 1; }

# 从 xcconfig 解析 App Group，签名时不能写入未展开的 $(APP_GROUP_ID)
app_group="$(awk -F'=' '/^[[:space:]]*APP_GROUP_ID[[:space:]]*=/ {gsub(/[[:space:]]/,"",$2); print $2}' "$root/Config/Shared.xcconfig")"
[[ -n "$app_group" ]] || app_group="group.com.guofan.checktoken"

resolved_dir="$(mktemp -d)"
trap 'rm -rf "$resolved_dir"' EXIT
resolve_entitlements() {
    local source="$1" target="$2"
    python3 - "$source" "$target" "$app_group" <<'PY'
import plistlib, sys
source, target, group = sys.argv[1], sys.argv[2], sys.argv[3]
data = plistlib.loads(open(source, 'rb').read())
groups = data.get('com.apple.security.application-groups') or []
data['com.apple.security.application-groups'] = [g.replace('$(APP_GROUP_ID)', group) for g in groups]
if data.get('com.apple.security.app-sandbox'):
    # 本地 ad-hoc 签名没有 Team ID，库校验会拒绝加载内嵌框架
    data['com.apple.security.cs.disable-library-validation'] = True
open(target, 'wb').write(plistlib.dumps(data))
PY
}

sign() {
    local target="$1" entitlements="$2"
    if [[ -n "$entitlements" ]]; then
        codesign --force --sign "$identity" --timestamp=none \
            --entitlements "$entitlements" "$target"
    else
        codesign --force --sign "$identity" --timestamp=none "$target"
    fi
}


# 由内向外签名：框架 → 小组件扩展 → 主程序
for framework in "$app"/Contents/Frameworks/*.framework; do
    [[ -d "$framework" ]] || continue
    sign "$framework" ""
done
for appex in "$app"/Contents/PlugIns/*.appex; do
    [[ -d "$appex" ]] || continue
    for nested in "$appex"/Contents/Frameworks/*.framework; do
        [[ -d "$nested" ]] || continue
        sign "$nested" ""
    done
    name="$(basename "$appex" .appex)"
    entitlements="$root/Widget/${name}.entitlements"
    if [[ -f "$entitlements" ]]; then
        resolve_entitlements "$entitlements" "$resolved_dir/$name.plist"
        sign "$appex" "$resolved_dir/$name.plist"
    else
        sign "$appex" ""
    fi
done
resolve_entitlements "$root/App/CheckToken.entitlements" "$resolved_dir/app.plist"
sign "$app" "$resolved_dir/app.plist"
codesign --verify --deep --strict --verbose=1 "$app"
print "签名完成（identity=$identity，App Group=$app_group）：$app"
