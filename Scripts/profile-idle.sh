#!/bin/zsh
set -euo pipefail

PID="$(pgrep -nx Lyromorph || true)"
if [[ -z "$PID" ]]; then
    print "Lyromorph is not running" >&2
    exit 2
fi

print "pid,rss_kb,cpu_percent,elapsed"
for sample in {1..6}; do
    ps -p "$PID" -o pid=,rss=,%cpu=,etime= | awk '{print $1","$2","$3","$4}'
    if [[ "$sample" -lt 6 ]]; then
        sleep 5
    fi
done
