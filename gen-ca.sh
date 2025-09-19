#!/bin/bash
set -e

# Load environment
source .env

CERT_DIR=./certs
mkdir -p "$CERT_DIR"

CA_KEY="$CERT_DIR/ca.key"
CA_CERT="$CERT_DIR/ca.crt"
CA_SERIAL="$CERT_DIR/ca.srl"

if [ -f "$CA_KEY" ] && [ -f "$CA_CERT" ]; then
    echo "[*] Using existing CA at $CA_CERT"
else
    echo "[*] Generating new CA with scheme: $SIG_SCHEME"
    $SSL_BIN genpkey -algorithm "$SIG_SCHEME" -out "$CA_KEY"
    $SSL_BIN req -new -x509 -key "$CA_KEY" -out "$CA_CERT" \
        -days 3650 -subj "/C=US/ST=State/L=City/O=Open5GS/OU=CA/CN=open5gs-ca"
    echo '01' > "$CA_SERIAL"
fi

echo "[+] CA ready:"
echo "  $CA_KEY"
echo "  $CA_CERT"

