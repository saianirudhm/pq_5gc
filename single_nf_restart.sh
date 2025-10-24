#!/bin/bash
set -euo pipefail

NF_TO_TEST=${1:-amf}  # Which NF to restart (amf, ausf, udr, etc.)
NEW_IMSI="001010000000002"      # Second UE IMSI (should already be in DB)

echo "=========================================="
echo "Single NF Restart Experiment"
echo "Testing NF: $NF_TO_TEST"
echo "=========================================="
echo ""

# Create directories and clear UE logs
mkdir -p captures
mkdir -p ue_logs
echo "[*] Clearing UE log file..."
docker exec ue rm -f /tmp/ue_times.log 2>/dev/null || true

# Start packet capture
echo "[+] Starting packet capture..."
sudo tshark -i any -f "net 172.22.0.0/16" -w /tmp/single_nf_${NF_TO_TEST}.pcap 2>/dev/null &
TCPDUMP_PID=$!
sleep 1

# Clean sequential restart of all NFs
echo "[+] Performing clean sequential restart of all NFs..."
./restart_nfs.sh sequential
sleep 5  # Wait for all subscriptions to complete

# Restart gNB
echo "[+] Restarting gNB..."
docker exec gnb supervisorctl restart gnb >/dev/null 2>&1
sleep 1

# Connect first UE with initial IMSI
echo "[+] Connecting first UE..."
docker exec ue supervisorctl restart ue >/dev/null 2>&1
sleep 5

# Disconnect first UE
echo "[+] Disconnecting first UE..."
docker exec ue supervisorctl stop ue >/dev/null 2>&1
sleep 2

# Restart the target NF
echo "[+] Restarting $NF_TO_TEST..."
RESTART_TIMESTAMP=$(date +%s.%N)
docker exec $NF_TO_TEST supervisorctl restart $NF_TO_TEST >/dev/null 2>&1
sleep 5  # Wait for NF to re-establish connections

# Mark timestamp before triggering second UE registration
REG_START_TIMESTAMP=$(date +%s.%N)

# Connect second UE with new IMSI
echo "[+] Connecting second UE (IMSI: $NEW_IMSI)..."
docker exec ue /UERANSIM/build/nr-ue -c /UERANSIM/config/ueransim-ue.yaml -i $NEW_IMSI >/dev/null 2>&1 &
UE2_PID=$!
sleep 8  # Wait for registration to complete

# Stop packet capture
echo "[+] Stopping packet capture..."
sudo kill $TCPDUMP_PID 2>/dev/null
wait $TCPDUMP_PID 2>/dev/null || true

sudo kill $UE2_PID 2>/dev/null
wait $UE2_PID 2>/dev/null || true

# Move capture file and fix permissions
sudo mv /tmp/single_nf_${NF_TO_TEST}.pcap captures/
sudo chown $USER:$USER captures/single_nf_${NF_TO_TEST}.pcap

# Copy UE registration times log
echo "[+] Extracting UE registration times from container..."
docker cp ue:/tmp/ue_times.log ue_logs/ue_times_single_nf_${NF_TO_TEST}.log 2>/dev/null || echo "Warning: No UE times log found"

echo ""
echo "=========================================="
echo "Capture complete!"
echo "=========================================="
echo ""

# Analyze the pcap
PCAP_FILE="captures/single_nf_${NF_TO_TEST}.pcap"

echo "TLS Handshake Analysis:"
echo "======================="

# Count total handshakes
TOTAL_HS=$(tshark -r $PCAP_FILE -Y "tls.handshake" 2>/dev/null | wc -l)
echo "Total TLS handshake messages: $TOTAL_HS"

# Count handshakes before NF restart
BEFORE_RESTART_HS=$(tshark -r $PCAP_FILE -Y "tls.handshake" -T fields -e frame.time_epoch 2>/dev/null | \
    awk -v cutoff="$RESTART_TIMESTAMP" '$1 < cutoff {count++} END {print count+0}')
echo "Handshakes before $NF_TO_TEST restart: $BEFORE_RESTART_HS"

# Count handshakes after NF restart but before second UE registration
AFTER_RESTART_BEFORE_REG_HS=$(tshark -r $PCAP_FILE -Y "tls.handshake" -T fields -e frame.time_epoch 2>/dev/null | \
    awk -v start="$RESTART_TIMESTAMP" -v end="$REG_START_TIMESTAMP" '$1 > start && $1 < end {count++} END {print count+0}')
echo "Handshakes after $NF_TO_TEST restart, before 2nd UE: $AFTER_RESTART_BEFORE_REG_HS"

# Count handshakes during second UE registration
DURING_REG_HS=$(tshark -r $PCAP_FILE -Y "tls.handshake" -T fields -e frame.time_epoch 2>/dev/null | \
    awk -v cutoff="$REG_START_TIMESTAMP" '$1 > cutoff {count++} END {print count+0}')
echo "Handshakes during 2nd UE registration: $DURING_REG_HS"

echo ""
echo ""
NF_IP=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' $NF_TO_TEST)
echo "Handshakes involving $NF_TO_TEST after restart (before 2nd UE):"
echo "($NF_TO_TEST IP: $NF_IP)"
tshark -r $PCAP_FILE -Y "tls.handshake and (ip.src == $NF_IP or ip.dst == $NF_IP)" -T fields -e frame.time_epoch -e ip.src -e ip.dst -e tls.handshake.type 2>/dev/null | \
    awk -v start="$RESTART_TIMESTAMP" -v end="$REG_START_TIMESTAMP" '$1 > start && $1 < end {print}' | head -20

echo ""
echo "Handshakes involving $NF_TO_TEST during 2nd UE registration:"
tshark -r $PCAP_FILE -Y "tls.handshake and (ip.src == $NF_IP or ip.dst == $NF_IP)" -T fields -e frame.time_epoch -e ip.src -e ip.dst -e tls.handshake.type 2>/dev/null | \
    awk -v cutoff="$REG_START_TIMESTAMP" '$1 > cutoff {print}' | head -20

echo ""
echo "======================="
echo ""

# Analyze UE registration times if log exists
if [ -f "ue_logs/ue_times_single_nf_${NF_TO_TEST}.log" ]; then
    python3 parse_ue_times.py "ue_logs/ue_times_single_nf_${NF_TO_TEST}.log"
fi

echo ""
echo "======================="
