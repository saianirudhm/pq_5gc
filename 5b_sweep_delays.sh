#!/bin/bash
set -euo pipefail

NUM_RUNS=${1:-10}
CRYPTO_TYPE=${2:-"light"}
OUTPUT_DIR=${3:-"5_captures"}
shift 3  # Remove first 3 arguments to access remaining args
DELAYS=("$@")  # Accept delays as arguments

# If no delays provided, use default
if [ ${#DELAYS[@]} -eq 0 ]; then
    DELAYS=(0.01 0.02 0.03 0.05 0.1 0.2 0.3 0.5 0.75 1.0)
fi

echo "=========================================="
echo "Rolling Mode Delay Sweep"
echo "Iterations per delay: $NUM_RUNS"
echo "Crypto: $CRYPTO_TYPE"
echo "Output: $OUTPUT_DIR"
echo "Delays: ${DELAYS[*]}"
echo "Total configurations: ${#DELAYS[@]}"
echo "=========================================="
echo ""

# Create directory for results
mkdir -p $OUTPUT_DIR

config_num=0
total_configs=${#DELAYS[@]}

for delay in "${DELAYS[@]}"; do
    config_num=$((config_num + 1))
    
    echo ""
    echo "=========================================="
    echo "Configuration $config_num / $total_configs"
    echo "Mode: rolling, Delay: ${delay}s"
    echo "=========================================="
    
    # Run measurement for this delay
    ./5a_measure_rolling.sh $NUM_RUNS $delay $CRYPTO_TYPE $OUTPUT_DIR
    
    # Clean up pcap files to save space
    echo "[+] Cleaning up pcap files..."
    rm -f $OUTPUT_DIR/rolling_run_*.pcap
    
done

echo ""
echo "=========================================="
echo "All measurements complete!"
echo "=========================================="
echo ""
echo "Results saved in 5_captures/ directory:"
for delay in "${DELAYS[@]}"; do
    echo "  - results_rolling_delay${delay}.csv"
done
echo ""
