#!/bin/bash
set -euo pipefail

echo "=========================================="
echo "Testing TLS Handshakes for All NF Restarts"
echo "Using ED25519 + P256"
echo "=========================================="
echo ""

# Update .env with signature scheme and KEM
echo "[+] Configuring .env for ED25519 + P256..."
sed -i "s|^SIG_SCHEME=.*|SIG_SCHEME=ED25519|g" .env
sed -i "s|^O5GS_IMAGE=.*|O5GS_IMAGE=open5gs:p256|g" .env

# Bring down existing stack
echo "[+] Bringing down existing stack..."
./down.sh >/dev/null 2>&1

# Regenerate certificates
echo "[+] Regenerating certificates..."
rm -rf certs/
./gen-ca.sh >/dev/null 2>&1
./gen-all.sh >/dev/null 2>&1

# Bring up the stack
echo "[+] Starting stack..."
./up.sh >/dev/null 2>&1

# Clear previous captures and create output CSV
echo "[+] Clearing previous captures..."
rm -rf 3_captures/
mkdir -p 3_captures
OUTPUT_CSV="3_captures/nf_restart_handshakes.csv"
echo "nf,handshakes_after_restart,handshakes_during_ue_reg" > $OUTPUT_CSV

# List of NFs to test 
NFS_TO_TEST="nrf ausf udr udm smf amf pcf bsf"

# Test each NF
for nf in $NFS_TO_TEST; do
    echo ""
    echo "=========================================="
    echo "Testing NF: $nf"
    echo "=========================================="
    
    # Run the single NF restart test (it will append to CSV directly)
    ./3a_single_nf_restart.sh $nf
    
    # Small delay between NF tests
    sleep 2
done

echo ""
echo "=========================================="
echo "All NF Restart Tests Complete!"
echo "Results saved to: $OUTPUT_CSV"
echo "=========================================="
echo ""

# Display summary
echo "Summary:"
cat $OUTPUT_CSV | column -t -s,
