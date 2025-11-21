#!/bin/bash
set -euo pipefail

NUM_RUNS=${1:-10}

# Delay values
LIGHT_DELAYS=(0.03)
HEAVY_DELAYS=(0.05)

echo "=========================================="
echo "Measuring Staggered Delays for All Crypto Cases"
echo "Light Crypto: P-256 + ED25519"
echo "Heavy Crypto: HQC-128 + SLHDSA(s)"
echo "Runs per delay: $NUM_RUNS"
echo "=========================================="
echo ""
echo "Light delays: ${LIGHT_DELAYS[*]}"
echo "Heavy delays: ${HEAVY_DELAYS[*]}"
echo ""

# Create directory
mkdir -p 6_captures

# ============================================
# LIGHT CRYPTO CASE: P-256 + ED25519
# ============================================
echo "=========================================="
echo "LIGHT CRYPTO CASE: P-256 + ED25519"
echo "=========================================="
echo ""

echo "[+] Configuring Light Crypto Case (P-256 + ED25519)..."
sed -i "s|^SIG_SCHEME=.*|SIG_SCHEME=ED25519|g" .env
sed -i "s|^O5GS_IMAGE=.*|O5GS_IMAGE=open5gs:p256|g" .env

echo "[+] Bringing down stack..."
./down.sh >/dev/null 2>&1

echo "[+] Regenerating certificates..."
rm -rf certs/
./gen-ca.sh >/dev/null 2>&1
./gen-all.sh >/dev/null 2>&1

echo "[+] Starting stack..."
./up.sh >/dev/null 2>&1

echo ""
delay_num=0
for delay in "${LIGHT_DELAYS[@]}"; do
    delay_num=$((delay_num + 1))
    echo ""
    echo "=========================================="
    echo "Light Crypto - Delay $delay_num / ${#LIGHT_DELAYS[@]}: ${delay}s"
    echo "=========================================="
    
    CSV_NAME="results_light_stagger${delay}.csv"
    ./6a_measure_startup_reg.sh "$NUM_RUNS" "$CSV_NAME" "$delay"
    
    # Clean up pcap files
    echo "[+] Cleaning up pcap files..."
    rm -f 6_captures/startup_run_*.pcap
done

echo ""
echo "=========================================="
echo "Light Crypto Case Complete!"
echo "=========================================="
echo ""

# ============================================
# HEAVY CRYPTO CASE: HQC-128 + SLHDSA(s)
# ============================================
echo "=========================================="
echo "HEAVY CRYPTO CASE: HQC-128 + SLHDSA(s)"
echo "=========================================="
echo ""

echo "[+] Configuring Heavy Crypto Case (HQC-128 + SLHDSA(s))..."
sed -i "s|^SIG_SCHEME=.*|SIG_SCHEME=sphincssha2128ssimple|g" .env
sed -i "s|^O5GS_IMAGE=.*|O5GS_IMAGE=open5gs:hqc128|g" .env

echo "[+] Bringing down stack..."
./down.sh >/dev/null 2>&1

echo "[+] Regenerating certificates..."
rm -rf certs/
./gen-ca.sh >/dev/null 2>&1
./gen-all.sh >/dev/null 2>&1

echo "[+] Starting stack..."
./up.sh >/dev/null 2>&1

echo ""
delay_num=0
for delay in "${HEAVY_DELAYS[@]}"; do
    delay_num=$((delay_num + 1))
    echo ""
    echo "=========================================="
    echo "Heavy Crypto - Delay $delay_num / ${#HEAVY_DELAYS[@]}: ${delay}s"
    echo "=========================================="
    
    CSV_NAME="results_heavy_stagger${delay}.csv"
    ./6a_measure_startup_reg.sh "$NUM_RUNS" "$CSV_NAME" "$delay"
    
    # Clean up pcap files
    echo "[+] Cleaning up pcap files..."
    rm -f 6_captures/startup_run_*.pcap
done

echo ""
echo "=========================================="
echo "Heavy Crypto Case Complete!"
echo "=========================================="
echo ""

# ============================================
# SUMMARY
# ============================================
echo "=========================================="
echo "ALL MEASUREMENTS COMPLETE!"
echo "=========================================="
echo ""
echo "Results saved in 6_captures/ directory:"
echo ""
echo "Light Crypto (P-256 + ED25519):"
for delay in "${LIGHT_DELAYS[@]}"; do
    echo "  - results_light_stagger${delay}.csv"
done
echo ""
echo "Heavy Crypto (HQC-128 + SLHDSA(s)):"
for delay in "${HEAVY_DELAYS[@]}"; do
    echo "  - results_heavy_stagger${delay}.csv"
done
echo ""
