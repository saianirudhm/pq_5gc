#!/bin/bash
# Usage: ./add_multiple_ues.sh <number_of_ues> <K> <OPC>
# Example: ./add_multiple_ues.sh 5 465B5CE8B199B49FAA5F0A2EE238A6BC E8ED289DEBA952E4283B54E88E6183CA

source ../.env 

NUM_UES=1000
KI=$UE1_KI
OPC=$UE1_OP


# Base IMSI
BASE_IMSI=001010000000000

for ((i=1; i<=NUM_UES; i++)); do
    # Increment IMSI
    IMSI=$(printf "001010%09d" $i)
    
    echo "Adding UE with IMSI: $IMSI"
    ./add_subscriber.sh "$IMSI" "$KI" "$OPC"
done
