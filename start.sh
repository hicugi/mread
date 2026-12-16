#!/usr/bin/env bash
#
# start.sh — run the mread services.
#
# Usage:
#   ./start.sh [--api] [--manager-api] [--manager-front] [--all] [--help]
#
#   (no flags)      same as --api: run the api on http://localhost:8000
#   --api           run the api on http://localhost:8000
#   --manager-api   run manager/api (downloader server) on http://localhost:3080
#   --manager-front run manager/front (admin UI, Vite dev server)
#   --all           run api + manager/api + manager/front
#
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

RUN_API=false
RUN_MANAGER_API=false
RUN_MANAGER_FRONT=false
PIDS=()

usage() {
  sed -n '3,12p' "${BASH_SOURCE[0]}" | cut -c3-
}

for arg in "$@"; do
  case "$arg" in
    --api) RUN_API=true ;;
    --manager-api) RUN_MANAGER_API=true ;;
    --manager-front) RUN_MANAGER_FRONT=true ;;
    --all) RUN_API=true; RUN_MANAGER_API=true; RUN_MANAGER_FRONT=true ;;
    --help | -h) usage; exit 0 ;;
    *) echo "unknown option: $arg" >&2; usage; exit 1 ;;
  esac
done

# Default: just the api.
if ! $RUN_API && ! $RUN_MANAGER_API && ! $RUN_MANAGER_FRONT; then
  RUN_API=true
fi

if { $RUN_MANAGER_API || $RUN_MANAGER_FRONT; } && [ ! -d "./manager/node_modules" ]; then
  echo "manager is not installed — run ./init.sh --manager first" >&2
  exit 1
fi

start() {
  echo "==> npm start --prefix ./$1"
  npm start --prefix "./$1" &
  PIDS+=("$!")
}

# ${PIDS[@]+...} guard: expanding an empty array is an error under `set -u` on bash 3.2.
trap 'kill ${PIDS[@]+"${PIDS[@]}"} 2>/dev/null || true' EXIT INT TERM

$RUN_API && start api
$RUN_MANAGER_API && start manager/api
$RUN_MANAGER_FRONT && start manager/front

wait
