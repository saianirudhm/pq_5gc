#!/bin/bash
set -euo pipefail

CASE=${1:-concurrent}  # "concurrent" or "sequential" or "rolling" or "staggered"
NUM_RUNS=${2:-10}

# Timing parameters (adjust based on your KEM/DSA)
STARTUP_WAIT=5
REG_WAIT=5
COOLDOWN=2

echo "=========================================="
echo "Measuring $CASE restart configuration"
echo "Runs: $NUM_RUNS"
echo "Startup wait: ${STARTUP_WAIT}s"
echo "=========================================="
echo ""

# Create captures and results directories
mkdir -p captures
mkdir -p ue_logs
rm -r captures/* 2>/dev/null || true
rm -r ue_logs/* 2>/dev/null || true

# Perform warmup run to clear any lingering state from ./up.sh
echo "[*] Performing warmup run to clear initial state..."
./restart_nfs.sh $CASE >/dev/null 2>&1
sleep $STARTUP_WAIT
docker exec gnb supervisorctl restart gnb >/dev/null 2>&1
sleep 1
docker exec ue supervisorctl restart ue >/dev/null 2>&1    
sleep $REG_WAIT
echo "[*] Warmup complete, starting measurements..."
echo ""

# Clear UE log file in container to avoid counting initial registration from ./up.sh
echo "[*] Clearing UE log file..."
docker exec ue rm -f /tmp/ue_times.log 2>/dev/null || true

# Create results CSV file with header
RESULTS_FILE="results_${CASE}.csv"
echo "run,startup_duration,startup_handshakes,startup_clienthellos,reg_handshakes,reg_clienthellos,gap_duration" > $RESULTS_FILE

for i in $(seq $NUM_RUNS); do
    echo "[+] Run $i / $NUM_RUNS"
    
    # Start packet capture for ENTIRE run (startup + registration)
    sudo tshark -i any -f "net 172.22.0.0/16" -w /tmp/${CASE}_run_${i}.pcap 2>/dev/null &
    TCPDUMP_PID=$!
    
    # Small delay to ensure tshark is ready
    sleep 0.5
    
    # Restart core network functions
    ./restart_nfs.sh $CASE
    
    # Wait for startup to complete
    sleep $STARTUP_WAIT
    
    # Mark timestamp BEFORE triggering UE registration (end of startup phase)
    STARTUP_END_TIMESTAMP=$(date +%s.%N)
    
    # Restart gNB and UE to trigger registration
    docker exec gnb supervisorctl restart gnb >/dev/null 2>&1
    sleep 1
    docker exec ue supervisorctl restart ue >/dev/null 2>&1
    
    # Wait for registration to complete
    sleep $REG_WAIT
    
    # Stop packet capture
    sudo kill $TCPDUMP_PID 2>/dev/null
    wait $TCPDUMP_PID 2>/dev/null || true
    
    # Move capture file and fix permissions
    sudo mv /tmp/${CASE}_run_${i}.pcap captures/
    sudo chown $USER:$USER captures/${CASE}_run_${i}.pcap
    
    # Extract TLS handshake timestamps (silent processing)
    FIRST_CH=$(tshark -r captures/${CASE}_run_${i}.pcap -Y "tls.handshake.type == 1" -T fields -e frame.time_epoch 2>/dev/null | head -n 1)
    LAST_STARTUP_SH=$(tshark -r captures/${CASE}_run_${i}.pcap -Y "tls.handshake.type == 2" -T fields -e frame.time_epoch 2>/dev/null | \
        awk -v cutoff="$STARTUP_END_TIMESTAMP" '$1 < cutoff {last=$1} END {print last}')
    FIRST_REG_CH=$(tshark -r captures/${CASE}_run_${i}.pcap -Y "tls.handshake.type == 1" -T fields -e frame.time_epoch 2>/dev/null | \
        awk -v cutoff="$STARTUP_END_TIMESTAMP" '$1 > cutoff {print $1; exit}')
    
    if [ -n "$FIRST_CH" ] && [ -n "$LAST_STARTUP_SH" ]; then
        STARTUP_DURATION=$(echo "$LAST_STARTUP_SH - $FIRST_CH" | bc)
        if [ -n "$FIRST_REG_CH" ]; then
            GAP=$(echo "$FIRST_REG_CH - $LAST_STARTUP_SH" | bc)
        else
            GAP="N/A"
        fi
    else
        STARTUP_DURATION="N/A"
        GAP="N/A"
    fi
    
    # Count handshakes (silent processing)
    STARTUP_HS=$(tshark -r captures/${CASE}_run_${i}.pcap -Y "tls.handshake" -T fields -e frame.time_epoch 2>/dev/null | \
        awk -v cutoff="$STARTUP_END_TIMESTAMP" '$1 < cutoff {count++} END {print count+0}')
    REG_HS=$(tshark -r captures/${CASE}_run_${i}.pcap -Y "tls.handshake" -T fields -e frame.time_epoch 2>/dev/null | \
        awk -v cutoff="$STARTUP_END_TIMESTAMP" '$1 > cutoff {count++} END {print count+0}')
    STARTUP_CH=$(tshark -r captures/${CASE}_run_${i}.pcap -Y "tls.handshake.type == 1" -T fields -e frame.time_epoch 2>/dev/null | \
        awk -v cutoff="$STARTUP_END_TIMESTAMP" '$1 < cutoff {count++} END {print count+0}')
    REG_CH=$(tshark -r captures/${CASE}_run_${i}.pcap -Y "tls.handshake.type == 1" -T fields -e frame.time_epoch 2>/dev/null | \
        awk -v cutoff="$STARTUP_END_TIMESTAMP" '$1 > cutoff {count++} END {print count+0}')
    
    # Write to CSV
    echo "$i,$STARTUP_DURATION,$STARTUP_HS,$STARTUP_CH,$REG_HS,$REG_CH,$GAP" >> $RESULTS_FILE
    
    # Longer delay between runs to let system cool down and resources settle
    # Important for heavy PQC to avoid resource exhaustion
    if [ $i -lt $NUM_RUNS ]; then
        sleep $COOLDOWN
    fi
done

# Copy UE registration times log
echo "[+] Extracting UE registration times from container..."
docker cp ue:/tmp/ue_times.log ue_logs/ue_times_${CASE}.log 2>/dev/null || echo "Warning: No UE times log found"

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

# Calculate statistics from CSV using awk
awk -F',' 'NR>1 {
    startup_sum+=$2; startup_sq_sum+=$2*$2;
    startup_hs_sum+=$3; startup_hs_sq_sum+=$3*$3;
    startup_ch_sum+=$4; startup_ch_sq_sum+=$4*$4;
    reg_hs_sum+=$5; reg_hs_sq_sum+=$5*$5;
    reg_ch_sum+=$6; reg_ch_sq_sum+=$6*$6;
    count++;
} 
END {
    if (count > 0) {
        startup_mean = startup_sum/count;
        startup_hs_mean = startup_hs_sum/count;
        startup_ch_mean = startup_ch_sum/count;
        reg_hs_mean = reg_hs_sum/count;
        reg_ch_mean = reg_ch_sum/count;
        
        startup_var = (startup_sq_sum/count) - (startup_mean*startup_mean);
        startup_hs_var = (startup_hs_sq_sum/count) - (startup_hs_mean*startup_hs_mean);
        startup_ch_var = (startup_ch_sq_sum/count) - (startup_ch_mean*startup_ch_mean);
        reg_hs_var = (reg_hs_sq_sum/count) - (reg_hs_mean*reg_hs_mean);
        reg_ch_var = (reg_ch_sq_sum/count) - (reg_ch_mean*reg_ch_mean);
        
        startup_std = sqrt(startup_var > 0 ? startup_var : 0);
        startup_hs_std = sqrt(startup_hs_var > 0 ? startup_hs_var : 0);
        startup_ch_std = sqrt(startup_ch_var > 0 ? startup_ch_var : 0);
        reg_hs_std = sqrt(reg_hs_var > 0 ? reg_hs_var : 0);
        reg_ch_std = sqrt(reg_ch_var > 0 ? reg_ch_var : 0);
        
        printf "Startup Duration:           %.4f ± %.4f s\n", startup_mean, startup_std;
        printf "Startup Handshake Messages: %.1f ± %.2f\n", startup_hs_mean, startup_hs_std;
        printf "Startup ClientHellos:       %.1f ± %.2f\n", startup_ch_mean, startup_ch_std;
        printf "Reg Handshake Messages:     %.1f ± %.2f\n", reg_hs_mean, reg_hs_std;
        printf "Reg ClientHellos:           %.1f ± %.2f\n", reg_ch_mean, reg_ch_std;
    }
}' $RESULTS_FILE

# Analyze UE registration times if log exists
if [ -f "ue_logs/ue_times_${CASE}.log" ]; then
    echo ""
    python3 parse_ue_times.py "ue_logs/ue_times_${CASE}.log"
fi

echo "==================="
echo ""
echo ""
