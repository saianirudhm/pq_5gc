#!/bin/bash
# Collect CPU utilization traces from all NF containers during an experiment
set -euo pipefail

INTERVAL=${1:-0.05}
DURATION=${2:-40}
OUTPUT_DIR=${3:-"1_cpu_traces"}

# Clean previous traces
rm -rf "$OUTPUT_DIR"/*
mkdir -p "$OUTPUT_DIR"

# NF containers to monitor
NF_CONTAINERS="nrf ausf udr udm smf upf amf pcf bsf"

echo "=========================================="
echo "Automated CPU Trace Collection"
echo "Interval: ${INTERVAL}s"
echo "Duration: ${DURATION}s"
echo "=========================================="
echo ""

# Stop all NFs, gNB, and UE before starting monitoring
echo "[+] Stopping all NFs, gNB, and UE..."
for nf in $NF_CONTAINERS; do
    docker exec $nf supervisorctl stop $nf >/dev/null 2>&1 &
done
docker exec gnb supervisorctl stop gnb >/dev/null 2>&1 || true
docker exec ue supervisorctl stop ue >/dev/null 2>&1 || true
wait
sleep 0.5

# Start monitoring in all containers
echo "[+] Starting CPU monitors in all containers..."
for nf in $NF_CONTAINERS; do
    docker exec -d $nf bash -c "/usr/local/bin/1b_monitor_nf.sh $INTERVAL $DURATION /tmp/nf_stats_\${HOSTNAME}.csv" 2>/dev/null
    echo "  Started: $nf"
done

echo ""
echo "[+] CPU monitoring started!"
sleep 0.5

# Start all NFs with rolling delay 2s (already stopped above)
echo "[+] Starting NFs (rolling start with 2s delay)..."
for nf in $NF_CONTAINERS; do
    docker exec $nf supervisorctl start $nf >/dev/null 2>&1 &
    sleep 2
done
wait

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
# 0.5 (stop UE/gNB) + 0.5 (monitor start) + 20 (rolling start: 10 NFs * 2s) + 5 (stabilize) + 2 (gNB) + 5 (UE reg) = 33s
ELAPSED=33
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
echo "  ./1c_plot_cpu_traces.py $OUTPUT_DIR"
