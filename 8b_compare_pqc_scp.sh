#!/bin/bash
set -euo pipefail

NUM_ITER=${1:-100}

echo "=========================================="
echo "Full PQC Evaluation - SCP vs NRF Comparison"
echo "Iterations per combo: $NUM_ITER"
echo "=========================================="
echo ""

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
echo "[+] Running full PQC evaluation with SCP enabled..."
./8a_evaluate_all_pqc.sh scp "$NUM_ITER"

echo ""
echo "=========================================="
echo "SCP ENABLED Case Complete!"
echo "=========================================="
echo ""
sleep 5

# ============================================
# CASE 2: SCP DISABLED
# ============================================
echo "=========================================="
echo "CASE 2: SCP DISABLED (NRF)"
echo "=========================================="
echo ""

echo "[+] Disabling SCP in all restart scripts..."
./toggle_scp.sh disable

echo ""
echo "[+] Running full PQC evaluation with SCP disabled..."
./8a_evaluate_all_pqc.sh nrf "$NUM_ITER"

echo ""
echo "=========================================="
echo "SCP DISABLED Case Complete!"
echo "=========================================="
echo ""

# ============================================
# FINAL SUMMARY
# ============================================
echo "=========================================="
echo "FULL PQC EVALUATION COMPLETE!"
echo "=========================================="
echo ""
echo "Results saved to 8_captures/:"
echo "  - 18 CSVs with SCP enabled (scp suffix)"
echo "  - 18 CSVs with SCP disabled (nrf suffix)"
echo "  - Total: 36 CSV files"
echo "  - Total measurements: $((36 * NUM_ITER * 2)) (startup + UE registration)"
echo ""
