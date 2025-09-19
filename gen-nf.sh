#!/bin/bash
set -e

if [ -z "$1" ]; then
    echo "Usage: $0 <NF_NAME>"
    exit 1
fi

NF_NAME=$1

# Load environment
source .env

CERT_DIR=./certs
mkdir -p "$CERT_DIR"

CA_KEY="$CERT_DIR/ca.key"
CA_CERT="$CERT_DIR/ca.crt"
CA_SERIAL="$CERT_DIR/ca.srl"

NF_KEY="$CERT_DIR/${NF_NAME}.key"
NF_CSR="$CERT_DIR/${NF_NAME}.csr"
NF_CERT="$CERT_DIR/${NF_NAME}.crt"

if [ ! -f "$CA_KEY" ] || [ ! -f "$CA_CERT" ]; then
    echo "[-] Missing CA. Run ./gen-ca.sh first."
    exit 1
fi

echo "[*] Generating key for $NF_NAME using $SIG_SCHEME"
$SSL_BIN genpkey -algorithm "$SIG_SCHEME" -out "$NF_KEY"

echo "[*] Generating CSR for $NF_NAME"
$SSL_BIN req -new -key "$NF_KEY" -out "$NF_CSR" \
    -subj "/C=US/ST=State/L=City/O=Open5GS/OU=$NF_NAME/CN=${NF_NAME}.localdomain"

echo "[*] Signing certificate for $NF_NAME"
$SSL_BIN x509 -req -in "$NF_CSR" -CA "$CA_CERT" -CAkey "$CA_KEY" \
    -CAserial "$CA_SERIAL" -out "$NF_CERT" -days 3650 -sha256

rm -f "$NF_CSR"

echo "[+] Generated certs for $NF_NAME:"
echo "  Key:  $NF_KEY"
echo "  Cert: $NF_CERT"

