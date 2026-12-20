#!/bin/zsh
set -euo pipefail

# Samples live CPU (%) and RSS (KiB) of a running Lyromorph process to CSV.
# Note: %CPU is reported by ps in one-core units (100.0 = one full core saturated).
# Usage: Scripts/profile-styles.sh [samples] [interval_seconds] [label]
SAMPLES="${1:-10}"
INTERVAL="${2:-1}"
LABEL="${3:-default}"

if ! PID=$(pgrep -x Lyromorph 2>/dev/null | head -n 1) || [[ -z "${PID}" ]]; then
  echo "ERROR: Lyromorph is not running. Launch Lyromorph and play audio before profiling." >&2
  exit 2
fi

CHIP="$(sysctl -n machdep.cpu.brand_string 2>/dev/null || echo unknown)"
CORES="$(sysctl -n hw.ncpu 2>/dev/null || echo unknown)"
MEM_BYTES="$(sysctl -n hw.memsize 2>/dev/null || echo 0)"
MACOS="$(sw_vers -productVersion 2>/dev/null || echo unknown)"
DISPLAYS="$(system_profiler SPDisplaysDataType 2>/dev/null | awk -F': ' '/Resolution:/{gsub(/^[ \t]+/, "", $2); print $2}' | paste -sd ';' -)"

echo "# Lyromorph live process profile"
echo "# Date: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
echo "# Label: ${LABEL}"
echo "# macOS: ${MACOS}"
echo "# Hardware: ${CHIP} (${CORES} cores, ${MEM_BYTES} bytes RAM)"
echo "# Displays: ${DISPLAYS:-unknown}"
echo "# PID: ${PID}"
echo "# Units: cpu_pct is ps %CPU (100.0 = 1 full core); rss_kb is resident set size in KiB"
echo "sample,timestamp_utc,label,pid,cpu_pct,rss_kb,threads"

for ((i = 1; i <= SAMPLES; i++)); do
  TS="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  LINE="$(ps -p "${PID}" -o %cpu=,rss= 2>/dev/null | awk '{print $1","$2}')"
  if [[ -z "${LINE}" ]]; then
    echo "ERROR: Lyromorph (PID ${PID}) exited during sampling." >&2
    exit 3
  fi
  THREADS="$(ps -M -p "${PID}" 2>/dev/null | awk 'NR>1{c++} END{print c+0}')"
  echo "${i},${TS},${LABEL},${PID},${LINE},${THREADS}"
  if ((i < SAMPLES)); then
    sleep "${INTERVAL}"
  fi
done
