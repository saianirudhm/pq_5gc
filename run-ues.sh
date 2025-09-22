#!/bin/bash

# Source environment file
source .env

# Unset the variables
unset UE1_IMSI UE1_OP UE1_KI

CSV="ueransim/ue_list.csv"
CONTAINER="ue"

i=0
while IFS=, read -r imsi k opc; do
    # Clean the variables
    opc=$(echo "$opc" | tr -d '\r')

    i=$((i+1))
    echo "[*] Launching UE $i with IMSI=$imsi"

    # Set the environment variables and call the init script directly
    docker exec "$CONTAINER" bash -c "
        export COMPONENT_NAME='ueransim-ue'
        export UE1_KI='$k'
        export UE1_OP='$opc'
        export UE1_IMSI='$imsi'

        # Call your init script directly
        /mnt/ueransim/ueransim-ue_init.sh
    "

    echo "[+] Finished UE $i"
done < <(tail -n +2 "$CSV")

docker cp ue:/tmp/ue_times.log ue_logs/ue_times.log
