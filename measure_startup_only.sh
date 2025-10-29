#!/bin/bash
set -euo pipefail

KEM=$1
DSA=$2
NUM_ITER=${3:-100}

echo "=========================================="
echo "Measuring Core Startup Time Only"
echo "KEM=$KEM, DSA=$DSA"
echo "Iterations: $NUM_ITER (Sequential + Rolling)"
echo "=========================================="
echo ""

# Create directories
mkdir -p captures
mkdir -p results

# Output CSV for this combination
COMBO_CSV="results/${KEM}_${DSA}_startup.csv"
echo "restart_type,iteration,startup_time" > $COMBO_CSV

# Clear any previous captures
rm -f captures/*.pcap 2>/dev/null || true

# Function to measure startup time
measure_startup() {
    local restart_type=$1
    local iter=$2
    
    # Start packet capture (only TLS traffic on port 7777)
    sudo tshark -i any -f "net 172.22.0.0/16 and port 7777" -w /tmp/startup_${iter}.pcap 2>/dev/null &
    sleep 0.5
    
    # Restart NFs with specified strategy
    ./restart_nfs.sh $restart_type >/dev/null 2>&1
    
    # Wait for startup to complete
    sleep 5
    
    # Mark end of startup phase
    STARTUP_END=$(date +%s.%N)
    
    # Stop packet capture - kill all tshark processes
    sudo pkill -f "tshark.*startup_${iter}.pcap" 2>/dev/null || true
    sleep 0.5
    
    # Move and fix permissions (check if file exists first)
    if [ -f /tmp/startup_${iter}.pcap ]; then
        sudo mv /tmp/startup_${iter}.pcap captures/
        sudo chown $USER:$USER captures/startup_${iter}.pcap
    else
        echo "  WARNING: Capture file not created for iteration $iter"
        echo "$restart_type,$iter,N/A" >> $COMBO_CSV
        return
    fi
    
    # Extract startup time (AUSF->NRF first ClientHello to last ServerHello)
    # AUSF ends in .11, NRF ends in .12
    PCAP="captures/startup_${iter}.pcap"
    
    # Get first ClientHello from AUSF (.11) to NRF (.12)
    FIRST_CH=$(tshark -r $PCAP -Y "tls.handshake.type == 1 and ip.dst == 172.22.0.12" \
        -T fields -e frame.time_epoch 2>/dev/null | head -n 1 || true)
    
    # Get last ServerHello before STARTUP_END
    LAST_SH=$(tshark -r $PCAP -Y "tls.handshake.type == 2" -T fields -e frame.time_epoch 2>/dev/null | \
        awk -v cutoff="$STARTUP_END" '$1 < cutoff {last=$1} END {print last}' || true)
    
    if [ -n "$FIRST_CH" ] && [ -n "$LAST_SH" ]; then
        STARTUP_TIME=$(echo "$LAST_SH - $FIRST_CH" | bc)
    else
        STARTUP_TIME="N/A"
    fi
    
    # Write to CSV
    echo "$restart_type,$iter,$STARTUP_TIME" >> $COMBO_CSV
    
    echo "  [$restart_type] Iteration $iter: ${STARTUP_TIME}s"
    
    # Small delay between iterations to ensure NFs are ready
    sleep 2
}

# Measure Sequential restarts
echo "[+] Measuring Sequential restarts..."
for i in $(seq 1 $NUM_ITER); do
    measure_startup "sequential" $i
done

echo ""
echo "[+] Sequential restarts complete. Starting rolling restarts..."
echo "[+] Measuring Rolling restarts..."
for i in $(seq 1 $NUM_ITER); do
    measure_startup "rolling" $i
done
echo "[+] Rolling restarts complete."

# Cleanup capture to save space
rm -rf captures/*.pcap

echo ""
echo "=========================================="
echo "Startup measurement complete for $KEM + $DSA"
echo "Results saved to: $COMBO_CSV"
echo "Total measurements: $(expr $NUM_ITER \* 2)"
echo "=========================================="
