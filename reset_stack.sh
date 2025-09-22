#!/bin/bash
set -euo pipefail

# Tear down any running services
./down.sh

# Remove certificates folder
rm -rf certs/

# Regenerate CA
./gen-ca.sh

# Generate all other necessary artifacts
./gen-all.sh

# Start services
./up.sh
