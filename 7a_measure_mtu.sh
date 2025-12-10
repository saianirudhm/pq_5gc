#!/bin/bash
set -euo pipefail

MTU=${1:-1500}
NUM_RUNS=${2:-100}
SCP_LABEL=${3:-"nrf"}  # "scp" or "nrf"

echo "=========================================="
echo "MTU Variation Experiment - Inner Script"
echo "MTU: $MTU"
echo "Runs: $NUM_RUNS"
echo "SCP Mode: $SCP_LABEL"
echo "=========================================="
echo ""

# Create directory
mkdir -p 7_captures

echo "[+] Setting MTU to $MTU in .env..."
sed -i "s|^DOCKER_MTU=.*|DOCKER_MTU=$MTU|g" .env

echo "[+] Starting stack..."
./up.sh >/dev/null 2>&1

echo ""
echo "[+] Running rolling delay measurements with rolling 0.05s delay..."
echo "[+] 100 runs with MTU $MTU"

# Use the SCP_LABEL passed as parameter
CSV_NAME="results_rolling_mtu${MTU}_${SCP_LABEL}_heavy.csv"
./5a_measure_rolling.sh "$NUM_RUNS" 0.2 heavy 7_captures

# Rename the output CSV with MTU in the name
mv "7_captures/results_rolling_delay0.2_heavy.csv" "7_captures/$CSV_NAME"

echo ""
echo "[+] Clearing pcap files..."
rm -f 7_captures/rolling_run_*.pcap

echo ""
echo "[+] Bringing down stack..."
./down.sh >/dev/null 2>&1

echo ""
echo "=========================================="
echo "MTU $MTU measurements complete!"
echo "Results: 7_captures/$CSV_NAME"
echo "=========================================="
