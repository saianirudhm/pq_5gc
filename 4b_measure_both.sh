#!/bin/bash
set -euo pipefail

NUM_RUNS=${1:-10}
CSV_SUFFIX=${2:-""}

echo "=========================================="
echo "Measuring Startup + Registration for All Cases"
echo "Light Crypto: P-256 + ED25519"
echo "Heavy Crypto: HQC-128 + SLHDSA(s)"
echo "Runs per case: $NUM_RUNS"
if [ -n "$CSV_SUFFIX" ]; then
    echo "CSV Suffix: $CSV_SUFFIX"
fi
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
if [ -n "$CSV_SUFFIX" ]; then
    ./4a_measure_startup_reg.sh "$NUM_RUNS" "results_light_${CSV_SUFFIX}.csv"
else
    ./4a_measure_startup_reg.sh "$NUM_RUNS" "results_light.csv"
fi

echo ""
echo "[+] Clearing pcap files..."
rm -f 4_captures/*.pcap

echo ""
echo "========================================="
echo "Light Crypto Case Complete!"
if [ -n "$CSV_SUFFIX" ]; then
    echo "Results: 4_captures/results_light_${CSV_SUFFIX}.csv"
else
    echo "Results: 4_captures/results_light.csv"
fi
echo "========================================="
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
if [ -n "$CSV_SUFFIX" ]; then
    ./4a_measure_startup_reg.sh "$NUM_RUNS" "results_heavy_${CSV_SUFFIX}.csv"
else
    ./4a_measure_startup_reg.sh "$NUM_RUNS" "results_heavy.csv"
fi

echo ""
echo "[+] Clearing pcap files..."
rm -f 4_captures/*.pcap

echo ""
echo "========================================="
echo "Heavy Crypto Case Complete!"
if [ -n "$CSV_SUFFIX" ]; then
    echo "Results: 4_captures/results_heavy_${CSV_SUFFIX}.csv"
else
    echo "Results: 4_captures/results_heavy.csv"
fi
echo "========================================="
echo ""

# ============================================
# SUMMARY
# ============================================
echo "=========================================="
echo "All Measurements Complete!"
echo "=========================================="
echo ""
echo "Results saved to:"
if [ -n "$CSV_SUFFIX" ]; then
    echo "  - 4_captures/results_light_${CSV_SUFFIX}.csv (P-256 + ED25519)"
    echo "  - 4_captures/results_heavy_${CSV_SUFFIX}.csv (HQC-128 + SLHDSA(s))"
else
    echo "  - 4_captures/results_light.csv (P-256 + ED25519)"
    echo "  - 4_captures/results_heavy.csv (HQC-128 + SLHDSA(s))"
fi
echo ""
