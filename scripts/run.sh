#!/usr/bin/env bash
# Copyright (c) 2026 Médoune Mitchell Fall — MIT License
# run.sh <output folder> [script=path] [build_run=number] [artifact=name]
# Starts the "Windows desk" workflow on the pushed branch, waits, then brings back the report and screenshots.
# Exit code: 0 when every check passed.
set -euo pipefail
[ $# -ge 1 ] || { sed -n '3,5s/^# //p' "$0"; exit 2; }
out=$1; shift
[ ! -e "$out" ] || { echo "$out already exists: give a new folder." >&2; exit 2; }
wf=windows-desk.yml; branch=$(git rev-parse --abbrev-ref HEAD)
git fetch -q origin "$branch"
[ "$(git rev-parse HEAD)" = "$(git rev-parse FETCH_HEAD)" ] || { echo "Push first: GitHub tests the pushed version, not this folder." >&2; exit 2; }
last() { gh run list -w "$wf" -b "$branch" -e workflow_dispatch -L 1 --json databaseId -q '.[0].databaseId // 0'; }
before=$(last); args=(); for a in "$@"; do args+=(-f "$a"); done
gh workflow run "$wf" --ref "$branch" "${args[@]}" >/dev/null
id=$before; for _ in $(seq 30); do sleep 2; id=$(last); [ "$id" = "$before" ] || break; done
[ "$id" != "$before" ] || { echo "GitHub did not start the run." >&2; exit 1; }
echo "Run $id"
code=0; gh run watch "$id" --exit-status --interval 10 >/dev/null || code=$?
gh run download "$id" -n windows-desk -D "$out" || { gh run view "$id" --log-failed | tail -40; exit 1; }
cat "$out/report.txt"; echo; ls "$out"
exit "$code"
