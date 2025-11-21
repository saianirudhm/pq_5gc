#!/bin/bash
set -euo pipefail

NUM_RUNS=${1:-10}

echo "=========================================="
echo "Measuring Startup + Registration for All Cases"
echo "Light Crypto: P-256 + ED25519"
echo "Heavy Crypto: HQC-128 + SLHDSA(s)"
echo "Runs per case: $NUM_RUNS"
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
./4a_measure_startup_reg.sh $NUM_RUNS "results_light.csv"

echo ""
echo "[+] Clearing pcap files..."
rm -f 4_captures/*.pcap

echo ""
echo "=========================================="
echo "Light Crypto Case Complete!"
echo "Results: 4_captures/results_light.csv"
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
./4a_measure_startup_reg.sh $NUM_RUNS "results_heavy.csv"

echo ""
echo "[+] Clearing pcap files..."
rm -f 4_captures/*.pcap

echo ""
echo "=========================================="
echo "Heavy Crypto Case Complete!"
echo "Results: 4_captures/results_heavy.csv"
echo "=========================================="
echo ""

# ============================================
# SUMMARY
# ============================================
echo "=========================================="
echo "All Measurements Complete!"
echo "=========================================="
echo ""
echo "Results saved to:"
echo "  - 4_captures/results_light.csv (P-256 + ED25519)"
echo "  - 4_captures/results_heavy.csv (HQC-128 + SLHDSA(s))"
echo ""
