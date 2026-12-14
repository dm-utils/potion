#!/usr/bin/env bash
# Downloads the screenshots of the latest finished run of one workflow on a branch into <dest>/<date>_<time>_<commit>/
# and rebuilds <dest>/index.html, a list of every run with a link to its contact sheet. Works from any folder.
# Usage: fetch_ci_shots.sh -R <owner/repo> <dest> [branch=develop] [--workflow ci.yml] [--artifact smoke-shots]
#        [--title <text>]
set -euo pipefail
usage="usage: fetch_ci_shots.sh -R <owner/repo> <dest> [branch=develop] [--workflow ci.yml] [--artifact smoke-shots] [--title <text>]"
repo="" workflow="ci.yml" artifact="smoke-shots" title="" args=()
while [ $# -gt 0 ]; do
  case "$1" in
    -R|--workflow|--artifact|--title)
      [ $# -ge 2 ] || { echo "$1 needs a value" >&2; echo "$usage" >&2; exit 2; }
      case "$1" in -R) repo="$2" ;; --workflow) workflow="$2" ;; --artifact) artifact="$2" ;; --title) title="$2" ;; esac
      shift 2 ;;
    -*) echo "unknown option $1" >&2; echo "$usage" >&2; exit 2 ;;
    *) args+=("$1"); shift ;;
  esac
done
if [ -z "$repo" ] || [ ${#args[@]} -lt 1 ] || [ ${#args[@]} -gt 2 ]; then
  echo "$usage" >&2
  exit 2
fi
dest="${args[0]}"
branch="${args[1]:-develop}"
title="${title:-${repo#*/}}"
title="${title//&/&amp;}"; title="${title//</&lt;}"; title="${title//>/&gt;}"

line=$(gh run list -R "$repo" --workflow "$workflow" --branch "$branch" --status completed --limit 1 \
  --json databaseId,headSha,createdAt --jq '.[0] // empty | "\(.databaseId) \(.headSha[0:7]) \(.createdAt)"')
if [ -z "$line" ]; then
  echo "no completed run of $workflow on $branch in $repo" >&2
  exit 1
fi
read -r id sha when <<< "$line"
stamp="$(echo "$when" | sed -E 's/T([0-9]{2}):([0-9]{2}).*/_\1\2/')_${sha}"
target="$dest/$stamp"
if [ -d "$target" ]; then echo "already have $stamp"; else
  # download into .part, rename only when complete, so a failed or interrupted run is fetched again next time
  part="$target.part"
  rm -rf -- "$part"
  trap 'rm -rf -- "$part"' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  mkdir -p "$part"
  if ! gh run download "$id" -R "$repo" -n "$artifact" -D "$part"; then
    echo "run $id ($sha): no artifact $artifact, or the download failed" >&2
    exit 1
  fi
  mv -- "$part" "$target"
  trap - EXIT INT TERM
  echo "downloaded run $id ($sha) -> $target"
fi

# overview of all runs, newest first
{
  echo '<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">'
  echo "<title>$title screenshots</title><style>body{margin:0;padding:16px;font-family:system-ui,sans-serif;background:#f4f6f8;color:#1d2a36}"
  echo 'a{color:#1F6F9F}li{margin:6px 0}@media (prefers-color-scheme:dark){body{background:#0f1720;color:#e6edf3}a{color:#5FD3C9}}</style></head><body>'
  echo "<h1>$title screenshots per CI run</h1><ul>"
  for d in $(ls -1 "$dest" | grep -E '^[0-9]{4}-[^.]+$' | sort -r); do
    n=$(ls -1 "$dest/$d" | grep -c '\.png$' || true)
    echo "<li><a href=\"$d/index.html\">$d</a> — $n screens</li>"
  done
  echo '</ul></body></html>'
} > "$dest/index.html"
echo "overview: $dest/index.html"
