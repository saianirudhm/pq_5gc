#!/bin/bash
set -euo pipefail

# Path to custom OpenSSL
OPENSSL=/opt/openssl/bin/openssl
CERT_DIR="./certs"
PORT=4433
NUM_ITERATIONS=10

# KEMs to test
KEMS=("prime256v1" "mlkem512" "hqc128")

# Signature schemes to test
SIGS=("ed25519" "mldsa44" "falcon512" "sphincssha2128fsimple" "sphincssha2128ssimple" "crossrsdp128balanced")

# Results file
RESULTS_CSV="tls_handshake_results.csv"
echo "kem,sig,handshake_time_mean,handshake_time_std" > $RESULTS_CSV

echo "=========================================="
echo "TLS Handshake Latency Measurement"
echo "Iterations per combination: $NUM_ITERATIONS"
echo "=========================================="
echo ""

for kem in "${KEMS[@]}"; do
    for sig in "${SIGS[@]}"; do
        echo "[+] Testing KEM=$kem, SIG=$sig"
        
        # Generate certificate and key for this combination
        if [ "$kem" == "prime256v1" ]; then
            # Classical ECDH
            $OPENSSL ecparam -name prime256v1 -genkey -out /tmp/test_server.key 2>/dev/null
        else
            # PQC KEM
            $OPENSSL genpkey -algorithm $kem -out /tmp/test_server.key 2>/dev/null
        fi
        
        # Generate certificate with specified signature algorithm
        $OPENSSL req -new -x509 -key /tmp/test_server.key -out /tmp/test_server.crt \
            -days 365 -subj "/CN=test.localdomain" -sigalg $sig 2>/dev/null
        
        # Start OpenSSL server in background
        $OPENSSL s_server -cert /tmp/test_server.crt -key /tmp/test_server.key \
            -accept $PORT -www -quiet >/dev/null 2>&1 &
        SERVER_PID=$!
        
        # Wait for server to start
        sleep 1
        
        # Array to store handshake times
        TIMES=()
        
        for i in $(seq $NUM_ITERATIONS); do
            # Measure handshake time using s_client with time command
            START=$(date +%s.%N)
            
            echo "Q" | timeout 5 $OPENSSL s_client -connect localhost:$PORT \
                -CAfile /tmp/test_server.crt -quiet >/dev/null 2>&1 || true
            
            END=$(date +%s.%N)
            DURATION=$(echo "$END - $START" | bc)
            
            TIMES+=($DURATION)
            
            # Small delay between iterations
            sleep 0.1
        done
        
        # Kill server
        kill $SERVER_PID 2>/dev/null || true
        wait $SERVER_PID 2>/dev/null || true
        
        # Calculate mean and stddev
        STATS=$(printf "%s\n" "${TIMES[@]}" | awk '{
            sum += $1
            sq_sum += $1 * $1
            count++
        }
        END {
            if (count > 0) {
                mean = sum / count
                var = (sq_sum / count) - (mean * mean)
                std = sqrt(var > 0 ? var : 0)
                printf "%.4f,%.4f", mean, std
            }
        }')
        
        # Append to CSV
        echo "$kem,$sig,$STATS" >> $RESULTS_CSV
        
        echo "  Mean: $(echo $STATS | cut -d, -f1)s, StdDev: $(echo $STATS | cut -d, -f2)s"
        echo ""
        
        # Cleanup
        rm -f /tmp/test_server.key /tmp/test_server.crt
    done
done

echo "=========================================="
echo "All measurements complete!"
echo "Results saved to: $RESULTS_CSV"
echo "=========================================="
echo ""

# Display summary table
echo "Summary:"
cat $RESULTS_CSV | column -t -s','
