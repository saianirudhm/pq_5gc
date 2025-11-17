#!/bin/bash
# Measure CPU consumption for a single UE registration experiment
set -euo pipefail

KEM=$1
DSA=$2
ITERATION=$3
OUTPUT_DIR=${4:-"cpu_results"}

mkdir -p "$OUTPUT_DIR"

NF_CONTAINERS="nrf scp ausf udr udm smf upf amf pcf bsf"

echo "[CPU Measurement] KEM=$KEM, DSA=$DSA, Iteration=$ITERATION"

# Take CPU snapshot BEFORE experiment
./snapshot_cpu.sh "$NF_CONTAINERS" "/tmp/cpu_before_${ITERATION}.csv" 2>/dev/null

# Run the actual experiment (restart NFs + UE registration)
./restart_nfs.sh rolling >/dev/null 2>&1
sleep 2  # Allow startup to complete

# Restart gNB and UE to trigger registration
docker exec gnb supervisorctl restart gnb >/dev/null 2>&1
sleep 1
docker exec ue supervisorctl restart ue >/dev/null 2>&1
sleep 5  # Wait for registration to complete

# Take CPU snapshot AFTER experiment
./snapshot_cpu.sh "$NF_CONTAINERS" "/tmp/cpu_after_${ITERATION}.csv" 2>/dev/null

# Calculate CPU delta per NF and total
python3 - <<EOF
import pandas as pd
import sys

before = pd.read_csv('/tmp/cpu_before_${ITERATION}.csv')
after = pd.read_csv('/tmp/cpu_after_${ITERATION}.csv')

# Merge on container name
merged = before.merge(after, on='container', suffixes=('_before', '_after'))

# Calculate delta in microseconds, convert to seconds
merged['cpu_delta_sec'] = (merged['cpu_usec_after'] - merged['cpu_usec_before']) / 1e6

# Save per-NF breakdown
merged[['container', 'cpu_delta_sec']].to_csv('${OUTPUT_DIR}/${KEM}_${DSA}_iter${ITERATION}_per_nf.csv', index=False)

# Calculate total
total_cpu = merged['cpu_delta_sec'].sum()

# Append to summary file
with open('${OUTPUT_DIR}/${KEM}_${DSA}_summary.csv', 'a') as f:
    f.write(f'${ITERATION},{total_cpu:.6f}\n')

print(f'Total CPU consumed: {total_cpu:.6f} seconds')
EOF

# Cleanup temp files
rm -f /tmp/cpu_before_${ITERATION}.csv /tmp/cpu_after_${ITERATION}.csv

echo "[CPU Measurement] Complete"
