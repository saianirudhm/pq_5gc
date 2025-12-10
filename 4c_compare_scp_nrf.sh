#!/bin/bash
set -euo pipefail

NUM_RUNS=${1:-100}

echo "=========================================="
echo "Startup + Registration: SCP vs NRF Comparison"
echo "=========================================="
echo "Runs per case: $NUM_RUNS"
echo ""

# Create directory
mkdir -p 4_captures

# ============================================
# CASE 1: SCP ENABLED
# ============================================
echo "=========================================="
echo "CASE 1: SCP ENABLED"
echo "=========================================="
echo ""

echo "[+] Bringing down stack..."
./down.sh >/dev/null 2>&1

echo "[+] Enabling SCP in all restart scripts..."
./toggle_scp.sh enable

echo ""
echo "[+] Running measurements with SCP enabled..."
./4b_measure_both.sh "$NUM_RUNS" "scp"

echo ""
echo "[+] Clearing pcap files..."
rm -f 4_captures/startup_run_*.pcap

echo ""
echo "=========================================="
echo "SCP ENABLED Case Complete!"
echo "Results:"
echo "  - 4_captures/results_light_scp.csv"
echo "  - 4_captures/results_heavy_scp.csv"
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
echo "[+] Running measurements with SCP disabled..."
./4b_measure_both.sh "$NUM_RUNS" "nrf"

echo ""
echo "[+] Clearing pcap files..."
rm -f 4_captures/startup_run_*.pcap

echo ""
echo "=========================================="
echo "SCP DISABLED Case Complete!"
echo "Results:"
echo "  - 4_captures/results_light_nrf.csv"
echo "  - 4_captures/results_heavy_nrf.csv"
echo "=========================================="
echo ""

# ============================================
# FINAL SUMMARY
# ============================================
echo "=========================================="
echo "ALL MEASUREMENTS COMPLETE!"
echo "=========================================="
echo ""
echo "Results saved to 4_captures/:"
echo ""
echo "SCP Enabled:"
echo "  - results_light_scp.csv"
echo "  - results_heavy_scp.csv"
echo ""
echo "SCP Disabled (NRF):"
echo "  - results_light_nrf.csv"
echo "  - results_heavy_nrf.csv"
echo ""
