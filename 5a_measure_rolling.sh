#!/bin/bash
set -euo pipefail

NUM_RUNS=${1:-10}
DELAY=${2:-1.0}
CRYPTO_TYPE=${3:-"light"}  # "light" or "heavy"
OUTPUT_DIR=${4:-"5_captures"}

CSV_NAME="results_rolling_delay${DELAY}_${CRYPTO_TYPE}.csv"

# Timing parameters
STARTUP_WAIT=1  # Wait after restart before starting gNB/UE
REG_WAIT=10     # Wait for registration to complete
COOLDOWN=2      # Delay between runs

echo "=========================================="
echo "Measuring Rolling Startup + First Registration"
echo "Runs: $NUM_RUNS"
echo "Delay: ${DELAY}s"
echo "Crypto: ${CRYPTO_TYPE}"
echo "Output: $OUTPUT_DIR/$CSV_NAME"
echo "=========================================="
echo ""

# Create directory
mkdir -p $OUTPUT_DIR

# Perform warmup run
echo "[*] Performing warmup run..."
docker exec gnb supervisorctl stop gnb >/dev/null 2>&1
docker exec ue supervisorctl stop ue >/dev/null 2>&1
./restart_nfs.sh rolling $DELAY >/dev/null 2>&1
sleep $STARTUP_WAIT
docker exec gnb supervisorctl start gnb >/dev/null 2>&1
sleep 1
docker exec ue supervisorctl start ue >/dev/null 2>&1    
sleep $REG_WAIT
echo "[*] Warmup complete, starting measurements..."
echo ""

# Clear UE log file in container
echo "[*] Clearing UE log file..."
docker exec ue rm -f /tmp/ue_times.log 2>/dev/null || true

# Create results CSV file with header
RESULTS_FILE="$OUTPUT_DIR/$CSV_NAME"
echo "run,startup_time,ue_reg_time" > $RESULTS_FILE

for i in $(seq $NUM_RUNS); do
    echo "[+] Run $i / $NUM_RUNS"
    
    # Stop gNB and UE
    docker exec gnb supervisorctl stop gnb >/dev/null 2>&1
    docker exec ue supervisorctl stop ue >/dev/null 2>&1
    
    # Start packet capture
    PCAP_START=$(date +%s.%N)
    sudo tshark -i any -f "net 172.22.0.0/16 and port 7777" -w /tmp/rolling_run_${i}.pcap 2>/dev/null &
    TCPDUMP_PID=$!
    
    # Small delay to ensure tshark is ready
    sleep 0.5
    
    # Restart core network functions with rolling mode (pass timestamp file to capture exact start time)
    TIMESTAMP_FILE="/tmp/nf_start_timestamp_${i}.txt"
    ./restart_nfs.sh rolling $DELAY "$TIMESTAMP_FILE"
    
    # Read the timestamp recorded by restart_nfs.sh (after stops complete, before starts)
    FIRST_NF_START=$(cat "$TIMESTAMP_FILE")
    rm -f "$TIMESTAMP_FILE"
    
    # Wait for startup to complete
    sleep $STARTUP_WAIT
    
    # Mark timestamp BEFORE triggering UE registration
    BEFORE_UE_REG=$(date +%s.%N)
    
    # Start gNB and UE to trigger registration
    docker exec gnb supervisorctl start gnb >/dev/null 2>&1
    sleep 1
    docker exec ue supervisorctl start ue >/dev/null 2>&1
    
    # Wait for registration to complete
    sleep $REG_WAIT
    
    # Stop packet capture
    sudo kill $TCPDUMP_PID 2>/dev/null
    wait $TCPDUMP_PID 2>/dev/null || true
    
    # Move capture file and fix permissions
    sudo mv /tmp/rolling_run_${i}.pcap $OUTPUT_DIR/
    sudo chown $(id -u):$(id -g) $OUTPUT_DIR/rolling_run_${i}.pcap
    sudo chmod 644 $OUTPUT_DIR/rolling_run_${i}.pcap
    
    PCAP="$OUTPUT_DIR/rolling_run_${i}.pcap"
    
    # Find last ServerHello before UE registration started
    # Note: frame.time_epoch is already an absolute timestamp
    LAST_STARTUP_SH=$(tshark -r $PCAP -Y "tls.handshake.type == 2 and frame.time_epoch < $BEFORE_UE_REG" \
        -T fields -e frame.time_epoch 2>/dev/null | tail -n 1 || echo "")
    
    if [ -n "$LAST_STARTUP_SH" ]; then
        # Calculate startup time from first NF start to last ServerHello
        STARTUP_TIME=$(echo "$LAST_STARTUP_SH - $FIRST_NF_START" | bc)
    else
        STARTUP_TIME="N/A"
    fi
    
    # Placeholder for UE reg time (will be filled after loop)
    echo "$i,$STARTUP_TIME,placeholder" >> $RESULTS_FILE
    
    echo "  Startup: ${STARTUP_TIME}s"
    
    # Delay between runs
    if [ $i -lt $NUM_RUNS ]; then
        sleep $COOLDOWN
    fi
done

# Stop UE to flush log file
docker exec ue supervisorctl stop ue >/dev/null 2>&1

# Copy UE registration times log from container
echo ""
echo "[+] Extracting UE registration times from container..."
docker cp ue:/tmp/ue_times.log /tmp/ue_times_rolling_delay${DELAY}.log 2>/dev/null || touch /tmp/ue_times_rolling_delay${DELAY}.log

# Parse UE registration times and update CSV
if [ -s "/tmp/ue_times_rolling_delay${DELAY}.log" ]; then
    # Extract UE registration times (already in seconds)
    UE_TIMES=($(grep "Time(ns):" /tmp/ue_times_rolling_delay${DELAY}.log | awk -F': ' '{print $2}'))
    
    # Update CSV with UE registration times
    {
        echo "run,startup_time,ue_reg_time"
        tail -n +2 $RESULTS_FILE | while IFS=',' read -r run startup_time placeholder; do
            idx=$((run - 1))
            if [ $idx -lt ${#UE_TIMES[@]} ]; then
                echo "$run,$startup_time,${UE_TIMES[$idx]}"
            else
                echo "$run,$startup_time,0"
            fi
        done
    } > ${RESULTS_FILE}.tmp && mv ${RESULTS_FILE}.tmp $RESULTS_FILE
    
    # Clean up temp file
    rm -f /tmp/ue_times_rolling_delay${DELAY}.log
fi

echo ""
echo "=========================================="
echo "Measurement complete!"
echo "Results: $RESULTS_FILE"
echo "Captures: $OUTPUT_DIR/rolling_run_*.pcap"
echo "=========================================="
