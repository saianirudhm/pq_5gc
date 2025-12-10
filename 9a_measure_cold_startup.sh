#!/bin/bash
set -euo pipefail

# Cold startup measurement: bring up stack, stop all NFs, then restart with rolling 0.05s delay
# Measure time from start of rolling restart to completion of last NF start

NUM_RUNS=${1:-100}
OUTPUT_DIR=${2:-"9_results"}
DELAY=0.05  # Fixed 0.05s delay between NFs

# Create output directory
mkdir -p "$OUTPUT_DIR"
CSV_FILE="$OUTPUT_DIR/results_cold_startup.csv"

# Initialize CSV
echo "run,cold_startup_time" > "$CSV_FILE"

echo "Bringing up stack..."
./up.sh > /dev/null 2>&1

echo "Running $NUM_RUNS cold startup measurements..."

for run in $(seq 1 $NUM_RUNS); do
    if [ $((run % 10)) -eq 0 ]; then
        echo "  Run $run/$NUM_RUNS"
    fi
    
    # Stop all NFs
    NFS="nrf scp ausf udr udm smf amf pcf bsf"
    for nf in $NFS; do
        docker exec $nf supervisorctl stop $nf >/dev/null 2>&1 &
    done
    wait
    
    # Record start timestamp
    START_TIME=$(date +%s.%N)
    
    # Rolling start: all NFs except last with & (background), last without &
    NF_ARRAY=($NFS)
    NUM_NFS=${#NF_ARRAY[@]}
    
    for i in "${!NF_ARRAY[@]}"; do
        nf="${NF_ARRAY[$i]}"
        
        if [ $((i)) -lt $((NUM_NFS - 1)) ]; then
            # All but last: start in background with delay
            docker exec $nf supervisorctl start $nf >/dev/null 2>&1 &
            sleep $DELAY
        else
            # Last NF: start without background, no delay after
            docker exec $nf supervisorctl start $nf >/dev/null 2>&1 &
        fi
    done
    
    # Record end timestamp
    END_TIME=$(date +%s.%N)

    wait
    
    # Calculate elapsed time in seconds
    ELAPSED=$(echo "$END_TIME - $START_TIME" | bc)
    
    # Append to CSV
    echo "$run,$ELAPSED" >> "$CSV_FILE"
done

echo "Cold startup measurements complete. Results saved to: $CSV_FILE"
