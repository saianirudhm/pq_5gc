#!/bin/bash
# Compare CPU utilization with SCP enabled vs disabled
set -euo pipefail

NUM_ITERATIONS=${1:-10}

echo "=========================================="
echo "SCP vs NRF Comparison Experiment"
echo "Iterations per combo: $NUM_ITERATIONS"
echo "=========================================="
echo ""

# Run with SCP enabled
echo "=========================================="
echo "Phase 1: Testing with SCP ENABLED"
echo "=========================================="
./toggle_scp.sh enable
./2a_measure_cpu_all.sh "$NUM_ITERATIONS" "2_cpu_scp"

echo ""
echo "=========================================="
echo "Phase 2: Testing with SCP DISABLED"
echo "=========================================="
./toggle_scp.sh disable
./2a_measure_cpu_all.sh "$NUM_ITERATIONS" "2_cpu_nrf"

echo ""
echo "=========================================="
echo "Comparison Complete!"
echo "Results:"
echo "  - SCP enabled:  2_cpu_scp/"
echo "  - SCP disabled: 2_cpu_nrf/"
echo "=========================================="
