#!/bin/zsh
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

project="CheckToken.xcodeproj/project.pbxproj"
if [[ "${FORCE_GENERATE:-0}" != "1" && -f "$project" && "$project" -nt project.yml ]]; then
    print "工程已是最新（project.yml 未变更），跳过生成。使用 FORCE_GENERATE=1 强制重新生成。"
    exit 0
fi
if [[ "${SKIP_GENERATE:-0}" == "1" && -f "$project" ]]; then
    print "已按 SKIP_GENERATE=1 跳过工程生成，沿用现有 CheckToken.xcodeproj。"
    exit 0
fi
local_generator="$root/scripts/tools/xcodegen/bin/xcodegen"
if [[ -x "$local_generator" ]]; then
    generator="$local_generator"
elif command -v xcodegen >/dev/null 2>&1; then
    generator="$(command -v xcodegen)"
else
    temporary="$(mktemp -d)"
    trap 'rm -rf "$temporary"' EXIT
    if ! curl --fail --location --silent --show-error --retry 3 --retry-delay 2 \
        --output "$temporary/xcodegen.zip" \
        "https://github.com/yonaskolb/XcodeGen/releases/download/2.46.0/xcodegen.zip"; then
        if [[ -f "$project" ]]; then
            print -u2 "警告：无法下载 XcodeGen，保留现有工程。请在网络可用时执行 FORCE_GENERATE=1 zsh scripts/generate-project.sh。"
            exit 0
        fi
        print -u2 "无法下载 XcodeGen 且工程不存在，请先解决网络问题。"
        exit 1
    fi
    unzip -q "$temporary/xcodegen.zip" -d "$temporary"
    generator="$temporary/xcodegen/bin/xcodegen"
fi

"$generator" generate --spec project.yml

