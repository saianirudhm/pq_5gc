#!/bin/bash
set -euo pipefail

NUM_RUNS=${1:-100}

echo "=========================================="
echo "SCP vs NRF Comparison Study"
echo "=========================================="
echo "Running rolling delay measurements with:"
echo "  - Iterations per delay: $NUM_RUNS"
echo "  - Light Crypto: P-256 + ED25519 (delays: 0.01-0.04s)"
echo "  - Heavy Crypto: HQC-128 + SLHDSA(s) (delays: 0.15-0.6s)"
echo ""
echo "Two configurations:"
echo "  1. SCP ENABLED  -> output to 5_scp/"
echo "  2. SCP DISABLED -> output to 5_nrf/"
echo "=========================================="
echo ""

# ============================================
# CASE 1: SCP ENABLED
# ============================================
echo "=========================================="
echo "CASE 1: SCP ENABLED"
echo "=========================================="
echo ""

./down.sh

echo "[+] Enabling SCP in all restart scripts..."
./toggle_scp.sh enable

echo ""
echo "[+] Running measurements with SCP enabled..."
./5c_measure_both_crypto.sh "$NUM_RUNS" 5_scp

echo ""
echo "=========================================="
echo "SCP ENABLED Case Complete!"
echo "=========================================="
echo ""

./down.sh

# ============================================
# CASE 2: SCP DISABLED
# ============================================
echo "=========================================="
echo "CASE 2: SCP DISABLED"
echo "=========================================="
echo ""

echo "[+] Disabling SCP in all restart scripts..."
./toggle_scp.sh disable

echo ""
echo "[+] Running measurements with SCP disabled..."
./5c_measure_both_crypto.sh "$NUM_RUNS" 5_nrf

echo ""
echo "=========================================="
echo "SCP DISABLED Case Complete!"
echo "=========================================="
echo ""

# ============================================
# FINAL SUMMARY
# ============================================
echo "=========================================="
echo "ALL EXPERIMENTS COMPLETE!"
echo "=========================================="
echo ""
echo "Results organized in:"
echo "  5_scp/ - SCP enabled measurements"
echo "  5_nrf/ - SCP disabled measurements"
echo ""
echo "Generated CSV files:"
echo ""
echo "SCP Enabled (5_scp/):"
ls -1 5_scp/results_rolling_delay*_light.csv 2>/dev/null | while read f; do echo "  - $(basename $f)"; done
ls -1 5_scp/results_rolling_delay*_heavy.csv 2>/dev/null | while read f; do echo "  - $(basename $f)"; done
echo ""
echo "SCP Disabled (5_nrf/):"
ls -1 5_nrf/results_rolling_delay*_light.csv 2>/dev/null | while read f; do echo "  - $(basename $f)"; done
ls -1 5_nrf/results_rolling_delay*_heavy.csv 2>/dev/null | while read f; do echo "  - $(basename $f)"; done
echo ""
echo "=========================================="
echo "Use 5d_plot_rolling_delays.py to visualize results"
echo "=========================================="
