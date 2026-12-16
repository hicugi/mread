#!/usr/bin/env bash
#
# init.sh — install dependencies for all mread sections and build the template.
#
# Usage:
#   ./init.sh [--manager] [--help]
#
#   --manager, -m   also install the manager packages (manager, manager/api,
#                   manager/front). Optional: only needed if you work on the
#                   manga manager / downloader.
#
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

WITH_MANAGER=false

usage() {
  sed -n '3,10p' "${BASH_SOURCE[0]}" | cut -c3-
}

for arg in "$@"; do
  case "$arg" in
    --manager | -m) WITH_MANAGER=true ;;
    --help | -h) usage; exit 0 ;;
    *) echo "unknown option: $arg" >&2; usage; exit 1 ;;
  esac
done

install() {
  echo "==> npm install ./$1"
  npm install --prefix "./$1"
}

install api
install to-pdf
install template

if $WITH_MANAGER; then
  # Installs manager's file: dependencies (./api, ./front) transitively.
  install manager
else
  echo "==> skipping manager (use --manager to include it)"
fi

echo "==> building template (vite build + inline bundle → api/public/index.html)"
npm run build --prefix ./template

echo "==> done"
