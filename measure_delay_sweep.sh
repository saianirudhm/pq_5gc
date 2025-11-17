#!/bin/bash
set -euo pipefail

NUM_RUNS=10
MODES=("staggered")
# MODES=("rolling")
DELAYS=(1.0)

echo "=========================================="
echo "Delay Sweep Measurement Campaign"
echo "Iterations per configuration: $NUM_RUNS"
echo "Total configurations: $((${#MODES[@]} * ${#DELAYS[@]}))"
echo "=========================================="
echo ""

# Create master results CSV
MASTER_CSV="delay_sweep_results.csv"
echo "mode,delay,startup_time_mean,startup_time_std,startup_hs_mean,startup_hs_std,ue_reg_time_mean,ue_reg_time_std,reg_hs_mean,reg_hs_std" > $MASTER_CSV

config_num=0
total_configs=$((${#MODES[@]} * ${#DELAYS[@]}))

for mode in "${MODES[@]}"; do
    for delay in "${DELAYS[@]}"; do
        config_num=$((config_num + 1))
        
        echo ""
        echo "=========================================="
        echo "Configuration $config_num / $total_configs"
        echo "Mode: $mode, Delay: ${delay}s"
        echo "=========================================="
        
        # Update restart_nfs.sh with the specified delay
        if [ "$mode" == "staggered" ]; then
            sed -i "s|^STAGGERED_DELAY=.*|STAGGERED_DELAY=$delay|g" restart_nfs.sh
        else
            sed -i "s|^ROLLING_DELAY=.*|ROLLING_DELAY=$delay|g" restart_nfs.sh
        fi
        
        # Run measurement, show output, and capture CSV line
        sudo ./measure_startup_reg.sh $mode $NUM_RUNS | tee /tmp/measure_output.log
        CSV_LINE=$(tail -1 /tmp/measure_output.log)
        
        # Append mode,delay + CSV line to master CSV
        echo "${mode},${delay},${CSV_LINE}" >> $MASTER_CSV
        
        # Rename individual results file for archival
        mv results_${mode}.csv results_${mode}_delay${delay}.csv
        mv ue_logs/ue_times_${mode}.log ue_logs/ue_times_${mode}_delay${delay}.log 2>/dev/null || true
    done
done

echo ""
echo "=========================================="
echo "All measurements complete!"
echo "=========================================="
echo ""
echo "Master results saved to: $MASTER_CSV"
echo ""
echo "Summary:"
cat $MASTER_CSV | column -t -s','
echo ""
