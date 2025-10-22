#!/bin/bash
set -euo pipefail

IMSI_PREFIX="00101000000"

NUM_UES=255

for i in $(seq -w 0001 $NUM_UES); do
    IMSI="$IMSI_PREFIX$i"

    echo "Launching UE $i"
    docker exec -d ue /UERANSIM/build/nr-ue -c /UERANSIM/config/ueransim-ue.yaml -i $IMSI
    sleep 2
done

# BATCH_SIZE=10

# for ((i=1; i<=NUM_UES; i+=BATCH_SIZE)); do
#     START_IMSI=$(printf "%s%04d" "$IMSI_PREFIX" "$i")
#     echo "Launching batch starting with IMSI $START_IMSI"
#     docker exec -d ue /UERANSIM/build/nr-ue -c /UERANSIM/config/ueransim-ue.yaml -n $BATCH_SIZE -i $START_IMSI
#     sleep 1
# done