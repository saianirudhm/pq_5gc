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
#./up.sh

# Deploy UEs
./cold_start.sh

# Copy log file to host
#docker cp ue:/tmp/ue_times.log ue_logs/ue_times.log

# Calculate average registration time
#python3 parse_ue_times.py
