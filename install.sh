#!/bin/bash
# Use a fresh checkout. Never execute an old copy from the working directory.
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
case "${1:-apply}" in
  apply|restore|check|rehearse) action="${1:-apply}" ;;
  *) echo "Usage: install.sh [apply|restore|check|rehearse]" >&2; exit 2 ;;
esac
if [[ "$(uname -s)" != Darwin || "$(uname -m)" != arm64 || "$EUID" == 0 ]]; then
  echo '请在 Apple Silicon Mac 上以普通用户运行，不要使用 sudo 或 Rosetta。' >&2
  exit 1
fi
if ! xcode-select -p >/dev/null 2>&1; then
  echo '请先执行 xcode-select --install，安装后重试。' >&2
  exit 1
fi
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
git -c advice.detachedHead=false -c core.hooksPath=/dev/null clone -q --depth 1 --branch v1.0.0 https://github.com/3211562528/WeTypeGlass.git "$tmp/project"
"$tmp/project/glass" "$action"
