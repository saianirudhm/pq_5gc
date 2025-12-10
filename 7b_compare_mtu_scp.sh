#!/bin/bash
set -euo pipefail

NUM_RUNS=${1:-100}

echo "=========================================="
echo "MTU Variation Experiment"
echo "Heavy Crypto: HQC-128 + SLHDSA(f)"
echo "Comparing MTU 1500 vs 65535 with SCP vs NRF"
echo "=========================================="
echo ""

# Create directory
mkdir -p 7_captures

# ============================================
# CASE 1: SCP ENABLED
# ============================================
echo "=========================================="
echo "CASE 1: SCP ENABLED"
echo "=========================================="
echo ""

echo "[+] Bringing down stack..."
./down.sh >/dev/null 2>&1

echo "[+] Setting heavy cryptography (HQC-128 + SLHDSA(f))..."
sed -i "s|^SIG_SCHEME=.*|SIG_SCHEME=sphincssha2128fsimple|g" .env
sed -i "s|^O5GS_IMAGE=.*|O5GS_IMAGE=open5gs:hqc128|g" .env

echo "[+] Regenerating certificates..."
rm -rf certs/
./gen-ca.sh >/dev/null 2>&1
./gen-all.sh >/dev/null 2>&1

echo "[+] Enabling SCP in all restart scripts..."
./toggle_scp.sh enable

echo ""
echo "[+] Running measurements with MTU 1500..."
./7a_measure_mtu.sh 1500 "$NUM_RUNS" scp

echo "[+] Running measurements with MTU 65535..."
./7a_measure_mtu.sh 65535 "$NUM_RUNS" scp

echo ""
echo "=========================================="
echo "SCP ENABLED Case Complete!"
echo "Generated CSVs:"
echo "  - 7_captures/results_rolling_mtu1500_scp_heavy.csv"
echo "  - 7_captures/results_rolling_mtu65535_scp_heavy.csv"
echo "=========================================="
echo ""
sleep 5

# ============================================
# CASE 2: SCP DISABLED
# ============================================
echo "=========================================="
echo "CASE 2: SCP DISABLED"
echo "=========================================="
echo ""

echo "[+] Bringing down stack..."
./down.sh >/dev/null 2>&1

echo "[+] Disabling SCP in all restart scripts..."
./toggle_scp.sh disable

echo ""
echo "[+] Running measurements with MTU 1500..."
./7a_measure_mtu.sh 1500 "$NUM_RUNS" nrf

echo "[+] Running measurements with MTU 65535..."
./7a_measure_mtu.sh 65535 "$NUM_RUNS" nrf

echo ""
echo "=========================================="
echo "SCP DISABLED Case Complete!"
echo "Generated CSVs:"
echo "  - 7_captures/results_rolling_mtu1500_nrf_heavy.csv"
echo "  - 7_captures/results_rolling_mtu65535_nrf_heavy.csv"
echo "=========================================="
echo ""

# ============================================
# FINAL SUMMARY
# ============================================
echo "=========================================="
echo "ALL EXPERIMENTS COMPLETE!"
echo "=========================================="
echo ""
echo "Results saved to 7_captures/:"
echo ""
echo "SCP Enabled:"
echo "  - results_rolling_mtu1500_scp_heavy.csv"
echo "  - results_rolling_mtu65535_scp_heavy.csv"
echo ""
echo "SCP Disabled (NRF):"
echo "  - results_rolling_mtu1500_nrf_heavy.csv"
echo "  - results_rolling_mtu65535_nrf_heavy.csv"
echo ""
