#!/bin/bash
# Collect CPU usage from all NF containers using cgroup stats
# Returns total CPU-seconds consumed across all NFs

CONTAINERS=${1:-"nrf scp ausf udr udm smf upf amf pcf bsf"}
OUTPUT=${2:-"/tmp/cpu_snapshot.csv"}

echo "timestamp,container,cpu_usec" > "$OUTPUT"
TIMESTAMP=$(date +%s.%N)

for container in $CONTAINERS; do
    # Get cgroup path for container's main process (PID 1)
    cgpath=$(docker exec $container awk -F: '$1==0 {print $3}' /proc/1/cgroup 2>/dev/null)
    
    if [ -n "$cgpath" ]; then
        # Read CPU usage from cgroup v2
        cpu_usec=$(docker exec $container awk '/^usage_usec/ {print $2}' /sys/fs/cgroup${cgpath}/cpu.stat 2>/dev/null)
        
        if [ -n "$cpu_usec" ]; then
            echo "$TIMESTAMP,$container,$cpu_usec" >> "$OUTPUT"
        fi
    fi
done

# Calculate and print total
TOTAL_USEC=$(awk -F',' 'NR>1 {sum+=$3} END {print sum}' "$OUTPUT")
TOTAL_SEC=$(echo "scale=6; $TOTAL_USEC / 1000000" | bc -l)

echo "Total CPU usage: $TOTAL_SEC seconds" >&2
