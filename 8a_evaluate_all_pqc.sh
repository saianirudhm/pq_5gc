#!/bin/bash
set -euo pipefail

MODE=${1:-"nrf"}  # "nrf" or "scp"
NUM_ITER=${2:-100}

# PQC combinations to test
KEMS=("p256" "mlkem512" "hqc128")
# DSAS=("ED25519" "MLDSA44" "falcon512" "CROSSrsdp128balanced" "sphincssha2128fsimple" "sphincssha2128ssimple")
# KEMS=("hqc128")
DSAS=("sphincssha2128ssimple")

echo "=========================================="
echo "Full PQC Evaluation - 8a Script"
echo "Mode: $MODE"
echo "Iterations per combo: $NUM_ITER"
echo "Total combinations: $((${#KEMS[@]} * ${#DSAS[@]}))"
echo "=========================================="
echo ""

# Create results directory
mkdir -p 8_captures

echo "[+] Bringing down any existing stacks..."
./down.sh >/dev/null 2>&1

combo_num=0
total_combos=$((${#KEMS[@]} * ${#DSAS[@]}))

for dsa in "${DSAS[@]}"; do
    
    # Update .env with signature scheme
    echo ""
    echo "=========================================="
    echo "DSA Loop: Generating certificates for DSA=$dsa"
    echo "=========================================="
    sed -i "s|^SIG_SCHEME=.*|SIG_SCHEME=$dsa|g" .env
    
    # Regenerate certificates for this DSA
    echo "[+] Regenerating certificates..."
    rm -rf certs/
    ./gen-ca.sh >/dev/null 2>&1
    ./gen-all.sh >/dev/null 2>&1
    
    for kem in "${KEMS[@]}"; do
        combo_num=$((combo_num + 1))
        
        echo ""
        echo "=========================================="
        echo "Combo $combo_num / $total_combos: KEM=$kem, DSA=$dsa, Mode=$MODE"
        echo "=========================================="
        
        # Update .env with KEM image
        echo "[+] Updating .env with O5GS_IMAGE=open5gs:$kem"
        sed -i "s|^O5GS_IMAGE=.*|O5GS_IMAGE=open5gs:$kem|g" .env
        
        # Bring up the stack
        echo "[+] Starting stack..."
        ./up.sh >/dev/null 2>&1
        
        # Run rolling measurements using 5a script
        # Use rolling 0.1s delay for all measurements
        CSV_NAME="${kem}_${dsa}_${MODE}.csv"
        echo "[+] Running 5a with rolling 0.05s delay for $NUM_ITER iterations..."
        ./5a_measure_rolling.sh "$NUM_ITER" 0.05 heavy 8_captures
        
        # Rename the output CSV to include KEM, DSA, and MODE
        mv "8_captures/results_rolling_delay0.05_heavy.csv" "8_captures/$CSV_NAME"
        
        echo "[+] Results saved to 8_captures/$CSV_NAME"
        
        # Bring down the stack
        echo "[+] Stopping stack..."
        ./down.sh >/dev/null 2>&1
        
        # Clear pcap files to save space
        echo "[+] Clearing pcap files..."
        rm -f 8_captures/rolling_run_*.pcap
        
        echo ""
    done
    
    # Clear certificates after all KEMs tested with this DSA
    echo "[+] Clearing certificates for DSA=$dsa"
    rm -rf certs/
done

echo ""
echo "=========================================="
echo "All measurements complete!"
echo "=========================================="
echo ""
echo "Results saved to 8_captures/:"
echo "  - Total combinations: $total_combos"
echo "  - Iterations per combo: $NUM_ITER"
echo "  - Total measurements: $((total_combos * NUM_ITER * 2)) (startup + UE registration)"
echo ""
echo "CSV Files generated (18 total):"
for dsa in "${DSAS[@]}"; do
    for kem in "${KEMS[@]}"; do
        echo "  - ${kem}_${dsa}_${MODE}.csv"
    done
done
echo ""
