#!/bin/zsh
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

repo_name="${1:-}"
visibility="${2:-private}"
[[ -n "$repo_name" ]] || { print -u2 "用法：zsh scripts/publish-github.sh <仓库名> [public|private]"; exit 1; }

if [[ -z "${GITHUB_TOKEN:-}" ]]; then
    print "请先准备 GitHub Personal Access Token（需 repo 权限）："
    print "  1) 浏览器打开 https://github.com/settings/tokens/new"
    print "  2) 勾选 repo，生成后复制 token"
    print "  3) 重新运行本脚本，或先 export GITHUB_TOKEN=<你的 token>"
    print ""
    read -r "GITHUB_TOKEN?粘贴 GitHub Token（输入内容不会回显）: "
    export GITHUB_TOKEN
fi
[[ -n "$GITHUB_TOKEN" ]] || { print -u2 "未提供 Token，已取消。"; exit 1; }

api() {
    curl -sS -H "Authorization: Bearer $GITHUB_TOKEN" \
         -H "Accept: application/vnd.github+json" \
         -H "X-GitHub-Api-Version: 2022-11-28" \
         "$@"
}

user_json="$(api https://api.github.com/user)"
login="$(print -r -- "$user_json" | python3 -c 'import json,sys
try:
    print(json.load(sys.stdin)["login"])
except Exception:
    sys.exit(1)' 2>/dev/null || true)"
if [[ -z "$login" ]]; then
    print -u2 "GitHub 鉴权失败，请检查 Token 是否有效、是否勾选了 repo 权限。"
    print -r -- "$user_json" | head -3 >&2
    exit 1
fi
print "当前 GitHub 账号：$login"

existing="$(api "https://api.github.com/repos/$login/$repo_name" | python3 -c 'import json,sys
try:
    print(json.load(sys.stdin).get("full_name",""))
except Exception:
    print("")' 2>/dev/null || true)"

if [[ -z "$existing" ]]; then
    print "创建仓库 $login/$repo_name（$visibility）…"
    api -X POST https://api.github.com/user/repos \
        -d "{\"name\":\"$repo_name\",\"private\":$([[ "$visibility" == "private" ]] && echo true || echo false),\"description\":\"多平台 AI 用量与额度监控工具（macOS / iOS / Android / Windows）\",\"has_issues\":true,\"has_wiki\":true}" \
        >/dev/null
else
    print "仓库已存在：$existing"
fi

remote="https://github.com/$login/$repo_name.git"
git remote remove origin 2>/dev/null || true
git remote add origin "$remote"
print "设置远端：$remote"

print "推送 main 分支…"
git push -u origin main
print "完成。仓库地址：https://github.com/$login/$repo_name"
