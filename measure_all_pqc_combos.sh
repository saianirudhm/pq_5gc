#!/bin/bash
set -euo pipefail

NUM_ITER=${1:-10}

# PQC combinations to test
KEMS=("p256" "mlkem512" "hqc128")
# KEMS=("p256")
# DSAS=("ED25519" "MLDSA44" "falcon512" "CROSSrsdp128balanced" "sphincssha2128fsimple" "sphincssha2128ssimple")
DSAS=("sphincssha2128fsimple" "sphincssha2128ssimple")
# DSAS=("ED25519")
# DSAS=("MLDSA44" "falcon512" "CROSSrsdp128balanced")

echo "=========================================="
echo "PQC Performance Measurement Campaign"
echo "Iterations per combo: $NUM_ITER"
echo "Total combinations: $((${#KEMS[@]} * ${#DSAS[@]}))"
echo "=========================================="
echo ""

# Create results directory
mkdir -p results

# Master CSV with all raw data (startup and UE registration)
MASTER_CSV="results/all_measurements.csv"
echo "kem,dsa,iteration,startup_time,ue_reg_time" > $MASTER_CSV

combo_num=0
total_combos=$((${#KEMS[@]} * ${#DSAS[@]}))

echo "[+] Bringing down any existing stacks..."
./down.sh >/dev/null

for dsa in "${DSAS[@]}"; do
    
    # Update .env with signature scheme
    echo ""
    echo "=========================================="
    echo "Generating certificates for DSA=$dsa"
    echo "=========================================="
    sed -i "s|^SIG_SCHEME=.*|SIG_SCHEME=$dsa|g" .env
    
    # Regenerate certificates for this DSA
    echo "[+] Regenerating certificates..."
    sudo rm -rf certs/
    ./gen-ca.sh >/dev/null 2>&1
    ./gen-all.sh >/dev/null 2>&1
    
    for kem in "${KEMS[@]}"; do
        combo_num=$((combo_num + 1))
        
        echo ""
        echo "=========================================="
        echo "Combo $combo_num / $total_combos: KEM=$kem, DSA=$dsa"
        echo "=========================================="
        
        # Update .env with KEM image
        echo "[+] Updating .env with O5GS_IMAGE=open5gs:$kem"
        sed -i "s|^O5GS_IMAGE=.*|O5GS_IMAGE=open5gs:$kem|g" .env
        
        # Bring up the stack
        echo "[+] Starting stack..."
        ./up.sh >/dev/null 2>&1
        
        # Run combined startup and UE registration measurements
        ./measure_single_combo.sh $kem $dsa $NUM_ITER
        
        # Append individual results to master CSV
        tail -n +2 "results/${kem}_${dsa}.csv" | while IFS=, read -r iter startup uereg; do
            echo "$kem,$dsa,$iter,$startup,$uereg" >> $MASTER_CSV
        done
        
        # Bring down the stack
        echo "[+] Stopping stack..."
        ./down.sh >/dev/null
        
        echo ""
    done
    
    # Clear certificates after all KEMs tested with this DSA
    echo "[+] Clearing certificates for DSA=$dsa"
    sudo rm -rf certs/
done

echo ""
echo "=========================================="
echo "All measurements complete!"
echo "=========================================="
echo ""
echo "Results saved to:"
echo "  - Individual CSVs: results/<kem>_<dsa>.csv"
echo "  - Master CSV: $MASTER_CSV"
echo "  - Total measurements per combo: $NUM_ITER (startup + UE registration)"
echo ""
