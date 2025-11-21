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
mkdir -p 3_captures
mkdir -p ue_logs
echo "[*] Clearing UE log file..."
docker exec ue rm -f /tmp/ue_times.log 2>/dev/null || true

# Start packet capture
echo "[+] Starting packet capture..."
sudo tshark -i any -f "net 172.22.0.0/16" -w /tmp/single_nf_${NF_TO_TEST}.pcap 2>/dev/null &
TCPDUMP_PID=$!
sleep 1

docker exec gnb supervisorctl stop gnb >/dev/null 2>&1
docker exec ue supervisorctl stop ue >/dev/null 2>&1

# Clean sequential restart of all NFs
echo "[+] Performing clean sequential restart of all NFs..."
./restart_nfs.sh sequential
sleep 2  # Wait for all subscriptions to complete

# Restart gNB
echo "[+] Restarting gNB..."
docker exec gnb supervisorctl start gnb >/dev/null 2>&1
sleep 1

# Connect first UE with initial IMSI
echo "[+] Connecting first UE..."
docker exec ue supervisorctl start ue >/dev/null 2>&1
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

# If restarted NF is AMF, restart gNB (it needs to re-register with AMF)
if [ "$NF_TO_TEST" == "amf" ]; then
    echo "[+] Restarting gNB (AMF was restarted)..."
    docker exec gnb supervisorctl restart gnb >/dev/null 2>&1 || true
    sleep 2
fi

# Mark timestamp before triggering second UE registration
REG_START_TIMESTAMP=$(date +%s.%N)

# Connect second UE with new IMSI
echo "[+] Connecting second UE (IMSI: $NEW_IMSI)..."
docker exec ue /UERANSIM/build/nr-ue -c /UERANSIM/config/ueransim-ue.yaml -i $NEW_IMSI >/dev/null 2>&1 &
UE2_PID=$!
sleep 5  # Wait for registration to complete

# Stop UE process
sudo kill $UE2_PID 2>/dev/null || true
wait $UE2_PID 2>/dev/null || true

# Stop packet capture
echo "[+] Stopping packet capture..."
sudo kill $TCPDUMP_PID 2>/dev/null || true
wait $TCPDUMP_PID 2>/dev/null || true

# Move capture file and fix permissions
sudo mv /tmp/single_nf_${NF_TO_TEST}.pcap 3_captures/ || true
sudo chown $(id -u):$(id -g) 3_captures/single_nf_${NF_TO_TEST}.pcap || true
sudo chmod 644 3_captures/single_nf_${NF_TO_TEST}.pcap || true

# Copy UE registration times log
echo "[+] Extracting UE registration times from container..."
docker cp ue:/tmp/ue_times.log ue_logs/ue_times_single_nf_${NF_TO_TEST}.log 2>/dev/null || echo "Warning: No UE times log found"

echo ""
echo "=========================================="
echo "Capture complete!"
echo "=========================================="
echo ""

# Analyze the pcap
PCAP_FILE="3_captures/single_nf_${NF_TO_TEST}.pcap"

echo "TLS Handshake Analysis:"
echo "======================="

# Count handshakes after NF restart but before second UE registration (divided by 2 for CH+SH pairs)
AFTER_RESTART_BEFORE_REG_HS=$(tshark -r $PCAP_FILE -Y "tls.handshake" -T fields -e frame.time_epoch 2>/dev/null | \
    awk -v start="$RESTART_TIMESTAMP" -v end="$REG_START_TIMESTAMP" '$1 > start && $1 < end {count++} END {print count/2}')
echo "Handshakes after $NF_TO_TEST restart: $AFTER_RESTART_BEFORE_REG_HS"

# Count handshakes during second UE registration (divided by 2 for CH+SH pairs)
DURING_REG_HS=$(tshark -r $PCAP_FILE -Y "tls.handshake" -T fields -e frame.time_epoch 2>/dev/null | \
    awk -v cutoff="$REG_START_TIMESTAMP" '$1 > cutoff {count++} END {print count/2}')
echo "Handshakes during 2nd UE registration: $DURING_REG_HS"

# Append results to CSV
OUTPUT_CSV="3_captures/nf_restart_handshakes.csv"
echo "$NF_TO_TEST,$AFTER_RESTART_BEFORE_REG_HS,$DURING_REG_HS" >> $OUTPUT_CSV

echo ""
echo ""
# Get primary IP (first one listed, usually control plane network)
NF_IP=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}} {{end}}' $NF_TO_TEST | awk '{print $1}')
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
