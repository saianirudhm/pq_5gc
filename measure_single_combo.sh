#!/bin/bash
set -euo pipefail

# Cleanup function to kill background processes on exit
cleanup() {
    local exit_code=$?
    # Kill any remaining tshark processes
    sudo pkill -f "tshark.*combo_.*\.pcap" 2>/dev/null || true
    exit $exit_code
}
trap cleanup EXIT INT TERM

KEM=$1
DSA=$2
NUM_ITER=${3:-10}

echo "=========================================="
echo "Measuring KEM=$KEM, DSA=$DSA"
echo "Iterations: $NUM_ITER"
echo "=========================================="
echo ""

# Create directories
mkdir -p captures
mkdir -p ue_logs
mkdir -p results

# Output CSV for this combination
COMBO_CSV="results/${KEM}_${DSA}.csv"
echo "iteration,startup_time,ue_reg_time" > $COMBO_CSV

# Clear any previous captures and UE logs once
rm -f captures/*.pcap 2>/dev/null || true
rm -f ue_logs/*.log 2>/dev/null || true
docker exec ue rm -f /tmp/ue_times.log 2>/dev/null || true

for i in $(seq 1 $NUM_ITER); do
    echo "[+] Iteration $i / $NUM_ITER"
    
    # Start packet capture (only TLS traffic on port 7777)
    sudo tshark -i any -f "net 172.22.0.0/16 and port 7777" -w /tmp/combo_${i}.pcap 2>/dev/null &
    TCPDUMP_PID=$!
    sleep 0.5  # Reduced from 1s
    
    # Sequential restart of NFs
    ./restart_nfs.sh sequential >/dev/null 2>&1
    
    # Wait for startup to complete (based on KEM weight)
    # Light PQC: 10s, Medium PQC: 12s, Heavy PQC: 18s
    sleep 1
    
    # Mark end of startup phase (for proper measurement separation)
    STARTUP_END=$(date +%s.%N)
    
    # Restart gNB and UE for cold start registration
    docker exec gnb supervisorctl restart gnb >/dev/null 2>&1
    sleep 0.5  # Reduced from 1s
    docker exec ue supervisorctl restart ue >/dev/null 2>&1
    
    # Wait for registration
    sleep 3
    
    # Stop packet capture
    sudo kill $TCPDUMP_PID 2>/dev/null
    wait $TCPDUMP_PID 2>/dev/null || true
    
    # Move and fix permissions
    sudo mv /tmp/combo_${i}.pcap captures/
    sudo chown $USER:$USER captures/combo_${i}.pcap
    
    # Extract startup time (first ClientHello to last ServerHello BEFORE UE registration)
    PCAP="captures/combo_${i}.pcap"
    FIRST_CH=$(tshark -r $PCAP -Y "tls.handshake.type == 1" -T fields -e frame.time_epoch 2>/dev/null | head -n 1)
    LAST_STARTUP_SH=$(tshark -r $PCAP -Y "tls.handshake.type == 2" -T fields -e frame.time_epoch 2>/dev/null | \
        awk -v cutoff="$STARTUP_END" '$1 < cutoff {last=$1} END {print last}')
    
    if [ -n "$FIRST_CH" ] && [ -n "$LAST_STARTUP_SH" ]; then
        STARTUP_TIME=$(echo "$LAST_STARTUP_SH - $FIRST_CH" | bc)
    else
        STARTUP_TIME="N/A"
    fi
    
    # Write startup time to CSV (UE reg time will be added later)
    echo "$i,$STARTUP_TIME," >> $COMBO_CSV
    
    echo "  Startup: ${STARTUP_TIME}s"
    
    # Delay between iterations
    if [ $i -lt $NUM_ITER ]; then
        sleep 2  # Reduced from 5s
    fi
done

# Copy UE registration times once after all iterations
echo "[+] Extracting UE registration times..."
docker cp ue:/tmp/ue_times.log ue_logs/${KEM}_${DSA}_all.log 2>/dev/null || touch ue_logs/${KEM}_${DSA}_all.log

# Parse all UE registration times and update CSV in one go
if [ -s "ue_logs/${KEM}_${DSA}_all.log" ]; then
    # Create a temporary file with complete data
    {
        echo "iteration,startup_time,ue_reg_time"
        # Remove trailing comma from CSV before pasting UE times
        paste -d',' <(tail -n +2 $COMBO_CSV | sed 's/,$//')  <(grep "Time(ns):" ue_logs/${KEM}_${DSA}_all.log | awk -F': ' '{print $2}')
    } > ${COMBO_CSV}.tmp && mv ${COMBO_CSV}.tmp $COMBO_CSV || {
        # If paste fails (mismatched lines), fall back to N/A
        awk -F',' 'NR==1 {print; next} {sub(/,$/,""); print $0 ",N/A"}' $COMBO_CSV > ${COMBO_CSV}.tmp
        mv ${COMBO_CSV}.tmp $COMBO_CSV
    }
else
    # No UE times available, fill with N/A using awk
    awk -F',' 'NR==1 {print; next} {sub(/,$/,""); print $0 ",N/A"}' $COMBO_CSV > ${COMBO_CSV}.tmp
    mv ${COMBO_CSV}.tmp $COMBO_CSV
fi

echo ""
echo "=========================================="
echo "Measurement complete for $KEM + $DSA"
echo "Results saved to: $COMBO_CSV"
echo "=========================================="

