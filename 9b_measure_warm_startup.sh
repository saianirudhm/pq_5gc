#!/bin/bash
set -euo pipefail

IMSI_PREFIX="00101000000"
NUM_UES=${1:-100}
OUTPUT_DIR=${2:-"9_results"}

# Create output directory
mkdir -p "$OUTPUT_DIR"

echo "Bringing up stack..."
./up.sh > /dev/null 2>&1

echo "Clearing UE log file..."
docker exec ue rm -f /tmp/ue_times.log 2>/dev/null || true

echo "Launching initial UE to establish warm state..."
# Launch initial UE (0001) - this will be the "warmup" that gets logged but we'll skip
docker exec -d ue /UERANSIM/build/nr-ue -c /UERANSIM/config/ueransim-ue.yaml -i 001010000000001
sleep 3

echo "Clearing UE log file again..."
docker exec ue rm -f /tmp/ue_times.log 2>/dev/null || true

echo "Running $NUM_UES warm start UE registrations..."

# Launch NUM_UES UEs sequentially, just like warm_start.sh
for i in $(seq -w 0101 $((100 + NUM_UES))); do
    IMSI="$IMSI_PREFIX$i"
    UE_IDX=$((10#$i - 100))
    
    if [ $((UE_IDX % 10)) -eq 1 ] || [ $UE_IDX -eq $NUM_UES ]; then
        echo "  Launching UE $(printf "%03d" $UE_IDX) / $NUM_UES"
    fi
    
    docker exec -d ue /UERANSIM/build/nr-ue -c /UERANSIM/config/ueransim-ue.yaml -i $IMSI
    sleep 2
done

echo "Warm start measurements complete. Copying logs..."

# Copy UE log to output directory
docker cp ue:/tmp/ue_times.log "$OUTPUT_DIR/ue_times_warm_startup.log" 2>/dev/null || echo "Warning: No UE times log found"

echo "Results saved to: $OUTPUT_DIR/ue_times_warm_startup.log"
