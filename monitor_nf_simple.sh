#!/bin/bash
# Container CPU monitoring using cgroup stats (for the current container only)

INTERVAL=${1:-0.1}
DURATION=${2:-20}
OUTPUT=${3:-/tmp/nf_stats.csv}

echo "timestamp,container,cpu_percent" > "$OUTPUT"

HOSTNAME=$(hostname)
SAMPLES=$(awk "BEGIN {print int($DURATION / $INTERVAL)}")

# Get cgroup path for this process
pid=1
cgpath=$(awk -F: '$1==0 {print $3}' /proc/$pid/cgroup)
statfile="/sys/fs/cgroup${cgpath}/cpu.stat"

prev_cpu_usec=$(awk '/^usage_usec/ {print $2}' "$statfile")
prev_time=$(date +%s.%N)

for ((n=0; n<$SAMPLES; n++)); do
    sleep $INTERVAL
    curr_cpu_usec=$(awk '/^usage_usec/ {print $2}' "$statfile" 2>/dev/null)
    curr_time=$(date +%s.%N)
    time_delta=$(awk "BEGIN {printf \"%.6f\", $curr_time - $prev_time}")
    cpu_delta=$((curr_cpu_usec - prev_cpu_usec))
    if (( $(awk "BEGIN {print ($time_delta > 0)}") )); then
        CPU_PERCENT=$(awk "BEGIN {printf \"%.2f\", ($cpu_delta / ($time_delta * 10000.0))}")
    else
        CPU_PERCENT="0.00"
    fi
    echo "$curr_time,$HOSTNAME,$CPU_PERCENT" >> "$OUTPUT"
    prev_cpu_usec=$curr_cpu_usec
    prev_time=$curr_time
done