#!/bin/bash
set -euo pipefail

NUM_RUNS=${1:-10}
OUTPUT_DIR=${2:-"5_captures"}

echo "=========================================="
echo "Measuring Rolling Delays for All Crypto Cases"
echo "Light Crypto: P-256 + ED25519"
echo "Heavy Crypto: HQC-128 + SLHDSA(s)"
echo "Runs per delay: $NUM_RUNS"
echo "Output: $OUTPUT_DIR"
echo "=========================================="
echo ""

# ============================================
# LIGHT CRYPTO CASE: P-256 + ED25519
# ============================================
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
echo "[+] Running measurements for Light Crypto..."
echo "[+] Delays: 0.01, 0.02, 0.03, 0.04"
./5b_sweep_delays.sh "$NUM_RUNS" light "$OUTPUT_DIR" 0.03 0.04 0.06 0.08 0.1
# ./5b_sweep_delays.sh "$NUM_RUNS" light "$OUTPUT_DIR" 0.01 0.02 0.03 0.04 0.06 0.08 0.1

echo ""
echo "=========================================="
echo "Light Crypto Case Complete!"
echo "=========================================="
echo ""

# ============================================
# HEAVY CRYPTO CASE: HQC-128 + SLHDSA(s)
# ============================================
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
echo "[+] Running measurements for Heavy Crypto..."
echo "[+] Delays: 0.15, 0.3, 0.45, 0.6"
./5b_sweep_delays.sh "$NUM_RUNS" heavy "$OUTPUT_DIR" 0.45 0.6 0.8 1.0 1.5
# ./5b_sweep_delays.sh "$NUM_RUNS" heavy "$OUTPUT_DIR" 0.15 0.3 0.45 0.6 0.8 1.0 1.5

echo ""
echo "=========================================="
echo "Heavy Crypto Case Complete!"
echo "=========================================="
echo ""

# ============================================
# SUMMARY
# ============================================
echo "=========================================="
echo "All Measurements Complete!"
echo "Output directory: $OUTPUT_DIR"
echo "=========================================="

