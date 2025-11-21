#!/bin/bash
# Measure CPU consumption for a single UE registration experiment
set -euo pipefail

KEM=$1
DSA=$2
ITERATION=$3
OUTPUT_DIR=${4:-"2_cpu_results"}

mkdir -p "$OUTPUT_DIR"

NF_CONTAINERS="nrf ausf udr udm smf amf pcf bsf"

echo "[CPU Measurement] KEM=$KEM, DSA=$DSA, Iteration=$ITERATION"

# Stop all NFs first
for nf in $NF_CONTAINERS; do
    docker exec $nf supervisorctl stop $nf >/dev/null 2>&1 &
done
wait
sleep 0.5

# Take CPU snapshot BEFORE experiment
./2c_snapshot_cpu.sh "$NF_CONTAINERS" "/tmp/cpu_before_${ITERATION}.csv" 2>/dev/null

# Start NFs sequentially (one by one, blocking)
for nf in $NF_CONTAINERS; do
    docker exec $nf supervisorctl start $nf >/dev/null 2>&1
done
sleep 2  # Allow startup to complete

# Take CPU snapshot AFTER STARTUP (before registration)
./2c_snapshot_cpu.sh "$NF_CONTAINERS" "/tmp/cpu_after_startup_${ITERATION}.csv" 2>/dev/null

# Restart gNB and UE to trigger registration
docker exec gnb supervisorctl restart gnb >/dev/null 2>&1
sleep 1
docker exec ue supervisorctl restart ue >/dev/null 2>&1
sleep 5  # Wait for registration to complete

# Take CPU snapshot AFTER REGISTRATION
./2c_snapshot_cpu.sh "$NF_CONTAINERS" "/tmp/cpu_after_reg_${ITERATION}.csv" 2>/dev/null

# Calculate CPU deltas per NF for both phases
python3 - <<EOF
import pandas as pd

# Read all three snapshots
before = pd.read_csv('/tmp/cpu_before_${ITERATION}.csv')
after_startup = pd.read_csv('/tmp/cpu_after_startup_${ITERATION}.csv')
after_reg = pd.read_csv('/tmp/cpu_after_reg_${ITERATION}.csv')

# Calculate startup CPU (before -> after_startup)
startup = before.merge(after_startup, on='container', suffixes=('_before', '_after'))
startup['startup_cpu_sec'] = (startup['cpu_usec_after'] - startup['cpu_usec_before']) / 1e6

# Calculate registration CPU (after_startup -> after_reg)
reg = after_startup.merge(after_reg, on='container', suffixes=('_startup', '_reg'))
reg['reg_cpu_sec'] = (reg['cpu_usec_reg'] - reg['cpu_usec_startup']) / 1e6

# Combine into single result
result = startup[['container', 'startup_cpu_sec']].merge(
    reg[['container', 'reg_cpu_sec']], on='container'
)
result['iteration'] = ${ITERATION}
result['kem'] = '${KEM}'
result['dsa'] = '${DSA}'

# Reorder columns
result = result[['kem', 'dsa', 'iteration', 'container', 'startup_cpu_sec', 'reg_cpu_sec']]

# Append to combined CSV (create header if doesn't exist)
import os
csv_file = '${OUTPUT_DIR}/${KEM}_${DSA}_all_iterations.csv'
if not os.path.exists(csv_file):
    result.to_csv(csv_file, index=False, mode='w')
else:
    result.to_csv(csv_file, index=False, mode='a', header=False)

# Calculate totals for this iteration
total_startup = result['startup_cpu_sec'].sum()
total_reg = result['reg_cpu_sec'].sum()

print(f'Startup CPU: {total_startup:.6f}s, Registration CPU: {total_reg:.6f}s')
EOF

# Cleanup temp files
rm -f /tmp/cpu_before_${ITERATION}.csv /tmp/cpu_after_startup_${ITERATION}.csv /tmp/cpu_after_reg_${ITERATION}.csv

echo "[CPU Measurement] Complete"
