#!/bin/bash
set -euo pipefail

CASE=${1:-concurrent}  # "concurrent" or "sequential" or "rolling" or "staggered"
NUM_RUNS=${2:-10}

# Timing parameters 
# 1, 20, 2 worked for heavy crypto 
STARTUP_WAIT=1  # Match measure_single_combo.sh
REG_WAIT=20
COOLDOWN=2  # Increased to allow full state cleanup between runs

echo "=========================================="
echo "Measuring $CASE restart configuration"
echo "Runs: $NUM_RUNS"
echo "Startup wait: ${STARTUP_WAIT}s"
echo "=========================================="
echo ""

# Create captures and results directories
mkdir -p captures
mkdir -p ue_logs


# Perform warmup run to clear any lingering state from ./up.sh
echo "[*] Performing warmup run to clear initial state..."
docker exec gnb supervisorctl stop gnb >/dev/null 2>&1
docker exec ue supervisorctl stop ue >/dev/null 2>&1
./restart_nfs.sh $CASE >/dev/null 2>&1
sleep $STARTUP_WAIT
docker exec gnb supervisorctl start gnb >/dev/null 2>&1
sleep 1
docker exec ue supervisorctl start ue >/dev/null 2>&1    
sleep $REG_WAIT
echo "[*] Warmup complete, starting measurements..."
echo ""

# Clear UE log file in container to avoid counting initial registration from ./up.sh
echo "[*] Clearing UE log file..."
docker exec ue rm -f /tmp/ue_times.log 2>/dev/null || true

rm -r captures/* 2>/dev/null || true
rm -r ue_logs/* 2>/dev/null || true

# Create results CSV file with header
RESULTS_FILE="results_${CASE}.csv"
echo "run,startup_duration,startup_handshakes,startup_clienthellos,reg_handshakes,reg_clienthellos,gap_duration" > $RESULTS_FILE

for i in $(seq $NUM_RUNS); do
    echo "[+] Run $i / $NUM_RUNS"
    
    # Stop gNB and UE first to clear RAN state
    docker exec gnb supervisorctl stop gnb >/dev/null 2>&1
    docker exec ue supervisorctl stop ue >/dev/null 2>&1
    
    # Start packet capture (only TLS traffic on port 7777 - matching measure_single_combo.sh)
    sudo tshark -i any -f "net 172.22.0.0/16 and port 7777" -w /tmp/${CASE}_run_${i}.pcap 2>/dev/null &
    TCPDUMP_PID=$!
    
    # Small delay to ensure tshark is ready
    sleep 0.5
    
    # Restart core network functions
    ./restart_nfs.sh $CASE
    
    # Wait for startup to complete
    sleep $STARTUP_WAIT
    
    # Mark timestamp BEFORE triggering UE registration (end of startup phase)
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
    sudo mv /tmp/${CASE}_run_${i}.pcap captures/
    sudo chown $(id -u):$(id -g) captures/${CASE}_run_${i}.pcap
    sudo chmod 644 captures/${CASE}_run_${i}.pcap
    
    PCAP="captures/${CASE}_run_${i}.pcap"
    
    # Extract startup time (first ClientHello to NRF to last ServerHello before UE registration)
    # EXACTLY matching measure_single_combo.sh timing logic
    FIRST_CH=$(tshark -r $PCAP -Y "tls.handshake.type == 1 and ip.dst == 172.22.0.12" \
        -T fields -e frame.time_epoch 2>/dev/null | head -n 1 || echo "")
    
    # Find last ServerHello before UE registration started
    LAST_STARTUP_SH=$(tshark -r $PCAP -Y "tls.handshake.type == 2 and frame.time_epoch < $BEFORE_UE_REG" \
        -T fields -e frame.time_epoch 2>/dev/null | tail -n 1 || echo "")
    
    if [ -n "$FIRST_CH" ] && [ -n "$LAST_STARTUP_SH" ]; then
        STARTUP_TIME=$(echo "$LAST_STARTUP_SH - $FIRST_CH" | bc)
    else
        STARTUP_TIME="N/A"
    fi
    
    # Count startup handshakes (count ClientHellos only = number of handshakes initiated)
    STARTUP_HS=$(tshark -r $PCAP -Y "tls.handshake.type == 1 and frame.time_epoch < $BEFORE_UE_REG" 2>/dev/null | wc -l || echo "0")
    
    # Count registration handshakes (count ClientHellos only)
    REG_HS=$(tshark -r $PCAP -Y "tls.handshake.type == 1 and frame.time_epoch >= $BEFORE_UE_REG" 2>/dev/null | wc -l || echo "0")
    
    # Placeholder for UE reg time (will be filled from UERANSIM logs)
    UE_REG_TIME="placeholder"
    
    # Write to CSV
    echo "$i,$STARTUP_TIME,$STARTUP_HS,$UE_REG_TIME,$REG_HS" >> $RESULTS_FILE
    
    echo "  Startup: ${STARTUP_TIME}s, Startup HS: $STARTUP_HS, Reg HS: $REG_HS"
    
    # Longer delay between runs to let system cool down and resources settle
    if [ $i -lt $NUM_RUNS ]; then
        sleep $COOLDOWN
    fi
done

# Copy UE registration times log
echo ""
echo "[+] Extracting UE registration times from container..."
docker cp ue:/tmp/ue_times.log ue_logs/ue_times_${CASE}.log 2>/dev/null || touch ue_logs/ue_times_${CASE}.log

# Parse UE registration times and update CSV
if [ -s "ue_logs/ue_times_${CASE}.log" ]; then
    # Extract UE registration times (already in seconds format)
    UE_TIMES=($(grep "Time(ns):" ue_logs/ue_times_${CASE}.log | awk -F': ' '{print $2}'))
    
    # Update CSV with UE registration times
    {
        echo "run,startup_time,startup_handshakes,ue_reg_time,reg_handshakes"
        tail -n +2 $RESULTS_FILE | while IFS=',' read -r run startup_time startup_hs placeholder reg_hs; do
            idx=$((run - 1))
            if [ $idx -lt ${#UE_TIMES[@]} ]; then
                echo "$run,$startup_time,$startup_hs,${UE_TIMES[$idx]},$reg_hs"
            else
                echo "$run,$startup_time,$startup_hs,N/A,$reg_hs"
            fi
        done
    } > ${RESULTS_FILE}.tmp && mv ${RESULTS_FILE}.tmp $RESULTS_FILE
fi

echo ""
echo "=========================================="
echo "Measurement complete!"
echo "Pcap files: captures/${CASE}_run_*.pcap"
echo "Results CSV: $RESULTS_FILE"
echo "UE times: ue_logs/ue_times_${CASE}.log"
echo "=========================================="
echo ""

# Analyze results
echo "Summary Statistics:"
echo "==================="

# Calculate statistics from CSV using awk (force C locale for proper decimal parsing)
AWK_OUTPUT=$(LC_NUMERIC=C awk -F',' '
NR>1 {
    # Force numeric conversion by adding 0
    startup_time = $2 + 0;
    startup_hs = $3 + 0;
    ue_reg_time = $4 + 0;
    reg_hs = $5 + 0;
    
    if (startup_time > 0) {
        startup_sum += startup_time;
        startup_sq_sum += startup_time * startup_time;
        startup_count++;
    }
    
    startup_hs_sum += startup_hs;
    startup_hs_sq_sum += startup_hs * startup_hs;
    
    if (ue_reg_time > 0) {
        ue_reg_sum += ue_reg_time;
        ue_reg_sq_sum += ue_reg_time * ue_reg_time;
        ue_count++;
    }
    
    reg_hs_sum += reg_hs;
    reg_hs_sq_sum += reg_hs * reg_hs;
    
    count++;
} 
END {
    if (count > 0) {
        if (startup_count > 0) {
            startup_mean = startup_sum / startup_count;
            startup_var = (startup_sq_sum / startup_count) - (startup_mean * startup_mean);
            startup_std = sqrt(startup_var > 0 ? startup_var : 0);
            printf "a) Startup Time:            %.4f ± %.4f s\n", startup_mean, startup_std;
        } else {
            printf "a) Startup Time:            N/A\n";
        }
        
        startup_hs_mean = startup_hs_sum / count;
        startup_hs_var = (startup_hs_sq_sum / count) - (startup_hs_mean * startup_hs_mean);
        startup_hs_std = sqrt(startup_hs_var > 0 ? startup_hs_var : 0);
        printf "b) Startup Handshakes:      %.1f ± %.2f\n", startup_hs_mean, startup_hs_std;
        
        if (ue_count > 0) {
            ue_reg_mean = ue_reg_sum / ue_count;
            ue_reg_var = (ue_reg_sq_sum / ue_count) - (ue_reg_mean * ue_reg_mean);
            ue_reg_std = sqrt(ue_reg_var > 0 ? ue_reg_var : 0);
            printf "c) UE Registration Time:    %.4f ± %.4f s\n", ue_reg_mean, ue_reg_std;
        } else {
            printf "c) UE Registration Time:    N/A (no valid measurements)\n";
        }
        
        reg_hs_mean = reg_hs_sum / count;
        reg_hs_var = (reg_hs_sq_sum / count) - (reg_hs_mean * reg_hs_mean);
        reg_hs_std = sqrt(reg_hs_var > 0 ? reg_hs_var : 0);
        printf "d) Reg Handshakes:          %.1f ± %.2f\n", reg_hs_mean, reg_hs_std;
        
        # Output CSV line
        printf "CSV_LINE:%.4f,%.4f,%.1f,%.2f,%.4f,%.4f,%.1f,%.2f\n", startup_mean, startup_std, startup_hs_mean, startup_hs_std, ue_reg_mean, ue_reg_std, reg_hs_mean, reg_hs_std;
    }
}' $RESULTS_FILE)

# Print the statistics
echo "$AWK_OUTPUT" | grep -v "^CSV_LINE:"

echo "==================="
echo ""

# Output CSV line
CSV_LINE=$(echo "$AWK_OUTPUT" | grep "^CSV_LINE:" | sed 's/^CSV_LINE://')
if [ -n "$CSV_LINE" ]; then
    echo "$CSV_LINE"
fi
