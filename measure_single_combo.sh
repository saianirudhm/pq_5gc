#!/bin/bash
set -euo pipefail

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
mkdir -p cpu_logs

# Output CSV for this combination
COMBO_CSV="results/${KEM}_${DSA}.csv"
echo "iteration,startup_time,ue_reg_time" > $COMBO_CSV

# NF containers to monitor
NF_CONTAINERS="nrf scp ausf udr udm smf upf amf pcf bsf"

# Clear any previous captures and UE logs once
rm -f captures/*.pcap 2>/dev/null || true
rm -f ue_logs/*.log 2>/dev/null || true
docker exec ue rm -f /tmp/ue_times.log 2>/dev/null || true

for i in $(seq 1 $NUM_ITER); do
    echo "[+] Iteration $i / $NUM_ITER"
    
    # Stop UE and gNB
    # docker exec gnb supervisorctl stop gnb >/dev/null 2>&1
    # docker exec ue supervisorctl stop ue >/dev/null 2>&1

    # Prepare CPU log file
    # CPU_LOG="cpu_logs/${KEM}_${DSA}_iter${i}.csv"
    # echo "timestamp,container,cpu_percent" > $CPU_LOG
    
    # Start packet capture (only TLS traffic on port 7777)
    sudo tshark -i any -f "net 172.22.0.0/16 and port 7777" -w /tmp/combo_${i}.pcap 2>/dev/null &
    TCPDUMP_PID=$!
    sleep 0.5  # Reduced from 1s

    # Start in-container CPU/memory monitoring RIGHT BEFORE NF restart
    # for nf in $NF_CONTAINERS; do
    #     docker exec -d $nf bash -c "/usr/local/bin/monitor_nf.sh 0.05 20 /tmp/nf_stats_\${HOSTNAME}.csv" 2>/dev/null
    # done
    # sleep 0.2
    
    # Sequential restart of NFs (monitoring will capture this)
    ./restart_nfs.sh rolling >/dev/null 2>&1
    
    # Wait for startup to complete (based on KEM weight)
    # Light PQC: 10s, Medium PQC: 12s, Heavy PQC: 18s
    sleep 1
    
    # Mark timestamp before UE registration
    BEFORE_UE_REG=$(date +%s.%N)
    
    # Restart gNB and UE for cold start registration
    # docker exec gnb supervisorctl start gnb >/dev/null 2>&1
    # sleep 1
    # docker exec ue supervisorctl start ue >/dev/null 2>&1
    
    # Wait for registration
    # sleep 1
    
    # Collect CPU/memory stats from all containers
    # for nf in $NF_CONTAINERS; do
    #     # Kill the monitoring process
    #     docker exec $nf pkill -f monitor_nf.sh 2>/dev/null || true
    #     sleep 0.1
    #     # Copy the stats file
    #     docker cp $nf:/tmp/nf_stats_${nf}.localdomain.csv /tmp/${nf}_stats.csv 2>/dev/null || true
    #     if [ -f "/tmp/${nf}_stats.csv" ]; then
    #         tail -n +2 /tmp/${nf}_stats.csv >> $CPU_LOG
    #         rm /tmp/${nf}_stats.csv
    #     fi
    # done
    
    # Stop packet capture
    sudo kill $TCPDUMP_PID 2>/dev/null
    wait $TCPDUMP_PID 2>/dev/null || true

    # Move and fix permissions
    sudo mv /tmp/combo_${i}.pcap captures/
    sudo chown $(id -u):$(id -g) captures/combo_${i}.pcap
    sudo chmod 644 captures/combo_${i}.pcap
    
    
    # Extract startup time (first ClientHello to NRF to last ServerHello before UE registration)
    PCAP="captures/combo_${i}.pcap"
    FIRST_CH=$(tshark -r $PCAP -Y "tls.handshake.type == 1 and ip.dst == 172.22.0.12" \
        -T fields -e frame.time_epoch 2>/dev/null | head -n 1 || true)
    
    # Find last ServerHello before UE registration started
    LAST_STARTUP_SH=$(tshark -r $PCAP -Y "tls.handshake.type == 2 and frame.time_epoch < $BEFORE_UE_REG" \
        -T fields -e frame.time_epoch 2>/dev/null | tail -n 1 || true)
    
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
# echo "[+] Extracting UE registration times..."
# docker cp ue:/tmp/ue_times.log ue_logs/${KEM}_${DSA}_all.log 2>/dev/null || touch ue_logs/${KEM}_${DSA}_all.log

# # Parse all UE registration times and update CSV in one go
# if [ -s "ue_logs/${KEM}_${DSA}_all.log" ]; then
#     # Create a temporary file with complete data
#     {
#         echo "iteration,startup_time,ue_reg_time"
#         # Remove trailing comma from CSV before pasting UE times
#         paste -d',' <(tail -n +2 $COMBO_CSV | sed 's/,$//')  <(grep "Time(ns):" ue_logs/${KEM}_${DSA}_all.log | awk -F': ' '{print $2}')
#     } > ${COMBO_CSV}.tmp && mv ${COMBO_CSV}.tmp $COMBO_CSV || {
#         # If paste fails (mismatched lines), fall back to N/A
#         awk -F',' 'NR==1 {print; next} {sub(/,$/,""); print $0 ",N/A"}' $COMBO_CSV > ${COMBO_CSV}.tmp
#         mv ${COMBO_CSV}.tmp $COMBO_CSV
#     }
# else
#     # No UE times available, fill with N/A using awk
#     awk -F',' 'NR==1 {print; next} {sub(/,$/,""); print $0 ",N/A"}' $COMBO_CSV > ${COMBO_CSV}.tmp
#     mv ${COMBO_CSV}.tmp $COMBO_CSV
# fi

echo ""
echo "=========================================="
echo "Measurement complete for $KEM + $DSA"
echo "Results saved to: $COMBO_CSV"
echo "=========================================="

