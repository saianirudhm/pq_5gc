#!/bin/bash
# Collect CPU utilization traces from all NF containers during an experiment
set -euo pipefail

INTERVAL=${1:-0.05}
DURATION=${2:-40}
OUTPUT_DIR=${3:-"cpu_traces"}

mkdir -p "$OUTPUT_DIR"

# NF containers to monitor
# NF_CONTAINERS="nrf ausf udr udm smf upf amf pcf bsf"
NF_CONTAINERS="nrf scp ausf udr udm smf upf amf pcf bsf"

echo "=========================================="
echo "Automated CPU Trace Collection"
echo "Interval: ${INTERVAL}s"
echo "Duration: ${DURATION}s"
echo "=========================================="
echo ""

# Start monitoring in all containers
echo "[+] Starting CPU monitors in all containers..."
for nf in $NF_CONTAINERS; do
    docker exec -d $nf bash -c "/usr/local/bin/monitor_nf.sh $INTERVAL $DURATION /tmp/nf_stats_\${HOSTNAME}.csv" 2>/dev/null
    echo "  Started: $nf"
done

echo ""
echo "[+] CPU monitoring started!"
sleep 0.5

# Stop UE and gNB before restart
echo "[+] Stopping gNB and UE..."
docker exec gnb supervisorctl stop gnb >/dev/null 2>&1 || true
docker exec ue supervisorctl stop ue >/dev/null 2>&1 || true
sleep 0.5

# Restart all NFs sequentially (rolling = 9 NFs * 2s = 18s)
echo "[+] Restarting NFs (rolling restart with 2s delay)..."
./restart_nfs.sh rolling >/dev/null 2>&1

# Wait for NFs to stabilize after rolling restart completes
echo "[+] Waiting for NF startup to stabilize..."
sleep 5

# Restart gNB
echo "[+] Starting gNB..."
docker exec gnb supervisorctl start gnb >/dev/null 2>&1
sleep 2

# Restart UE (triggers registration)
echo "[+] Starting UE (triggering registration)..."
docker exec ue supervisorctl start ue >/dev/null 2>&1

# Wait for registration to complete
echo "[+] Waiting for UE registration..."
sleep 5

# Calculate remaining monitoring time
# 0.5 (monitor start) + 0.5 (stop UE/gNB) + 18 (rolling restart) + 5 (stabilize) + 2 (gNB) + 3 (pause) + 5 (UE reg) = 34s
ELAPSED=34
REMAINING=$((DURATION - ELAPSED))

if [ $REMAINING -gt 0 ]; then
    echo "[+] Monitoring for $REMAINING more seconds..."
    sleep $REMAINING
fi

# Give a bit of extra time for final writes
sleep 1

echo ""
echo "[+] Collecting traces from containers..."

# Collect CPU traces from all containers
for nf in $NF_CONTAINERS; do
    docker cp $nf:/tmp/nf_stats_${nf}.localdomain.csv "$OUTPUT_DIR/${nf}_trace.csv" 2>/dev/null && \
        echo "  Collected: $nf" || \
        echo "  Failed: $nf"
done

echo ""
echo "=========================================="
echo "Collection Complete!"
echo "=========================================="
echo ""
echo "What was captured:"
echo "  1. NF sequential restart (rolling)"
echo "  2. NF startup and TLS handshakes"
echo "  3. gNB restart"
echo "  4. UE registration"
echo ""
echo "Traces saved to: $OUTPUT_DIR/"
echo ""
echo "To visualize the traces, run:"
echo "  ./plot_cpu_traces.py $OUTPUT_DIR"
