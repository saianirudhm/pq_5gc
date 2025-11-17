#!/bin/bash
# Run CPU utilization experiment for multiple PQC combinations
set -euo pipefail

NUM_ITERATIONS=${1:-10}
OUTPUT_DIR="cpu_results"

# Clean previous results
rm -rf "$OUTPUT_DIR"
mkdir -p "$OUTPUT_DIR"

# PQC combinations to test
KEMS=("p256" "mlkem512" "hqc128")
# KEMS=("p256" "hqc128")

DSAS=("ED25519" "MLDSA44" "falcon512" "sphincssha2128fsimple" "sphincssha2128ssimple" "CROSSrsdp128balanced")
# DSAS=("ED25519" "MLDSA44" "sphincssha2128fsimple" "sphincssha2128ssimple")

total_combos=$((${#KEMS[@]} * ${#DSAS[@]}))
combo_num=0

echo "=========================================="
echo "CPU Utilization Experiment"
echo "KEMs: ${KEMS[@]}"
echo "DSAs: ${DSAS[@]}"
echo "Total combinations: $total_combos"
echo "Iterations per combo: $NUM_ITERATIONS"
echo "=========================================="
echo ""

echo "[+] Bringing down any existing stacks..."
./down.sh >/dev/null 2>&1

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
        
        # Initialize summary file
        echo "iteration,total_cpu_sec" > "$OUTPUT_DIR/${kem}_${dsa}_summary.csv"
        
        # Run multiple iterations
        for i in $(seq 1 $NUM_ITERATIONS); do
            echo "  Iteration $i / $NUM_ITERATIONS"
            ./measure_cpu_single.sh "$kem" "$dsa" "$i" "$OUTPUT_DIR"
            
            # Small delay between iterations
            sleep 2
        done
        
        # Bring down the stack
        echo "[+] Stopping stack..."
        ./down.sh >/dev/null 2>&1
    done
    
    # Clear certificates after all KEMs tested with this DSA
    echo "[+] Clearing certificates for DSA=$dsa"
    sudo rm -rf certs/
done

echo "=========================================="
echo "Experiment Complete!"
echo "Results saved to: $OUTPUT_DIR/"
echo "=========================================="
echo ""

# Generate summary statistics
python3 - <<'EOF'
import pandas as pd
import glob
import numpy as np

# Collect all summary files
summary_files = glob.glob('cpu_results/*_summary.csv')

results = []
for f in summary_files:
    # Extract KEM and DSA from filename
    parts = f.replace('cpu_results/', '').replace('_summary.csv', '').split('_')
    dsa = parts[-1]
    kem = '_'.join(parts[:-1])
    
    # Read data
    df = pd.read_csv(f)
    mean_cpu = df['total_cpu_sec'].mean()
    std_cpu = df['total_cpu_sec'].std()
    
    results.append({
        'KEM': kem,
        'DSA': dsa,
        'Mean_CPU_sec': mean_cpu,
        'Std_CPU_sec': std_cpu
    })

# Create summary dataframe
summary_df = pd.DataFrame(results)
summary_df = summary_df.sort_values('Mean_CPU_sec')

# Save summary
summary_df.to_csv('cpu_results/SUMMARY.csv', index=False)

print("\n=== CPU Utilization Summary ===")
print(summary_df.to_string(index=False))
print("\nDetailed summary saved to: cpu_results/SUMMARY.csv")
EOF
