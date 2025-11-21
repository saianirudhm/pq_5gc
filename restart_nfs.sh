#!/bin/bash
set -euo pipefail

NFS="nrf ausf udr udm smf amf pcf bsf"
MODE=${1:-concurrent}  # Default to concurrent, pass "sequential" or "staggered" as arg
DELAY=${2:-2.0}  # Default delay for rolling/staggered modes
TIMESTAMP_FILE=${3:-""}  # Optional: file to write start timestamp to

# Stop all NFs first
for nf in $NFS; do
    docker exec $nf supervisorctl stop $nf >/dev/null 2>&1 &
done
wait

# Record timestamp after stops complete (if requested)
if [ -n "$TIMESTAMP_FILE" ]; then
    date +%s.%N > "$TIMESTAMP_FILE"
fi

# Start NFs based on selected mode
if [ "$MODE" == "sequential" ]; then
    # Sequential: start all one-by-one
    for nf in $NFS; do
        docker exec $nf supervisorctl start $nf >/dev/null 2>&1
    done
    
elif [ "$MODE" == "staggered" ]; then
    # Staggered: NRF, SCP get head start, then rest in parallel
    docker exec nrf supervisorctl start nrf >/dev/null 2>&1 &
    sleep $DELAY
    
    # docker exec scp supervisorctl start scp >/dev/null 2>&1 &
    # sleep $DELAY

    # Start all remaining NFs in parallel
    for nf in ausf udr udm smf amf pcf bsf; do
        docker exec $nf supervisorctl start $nf >/dev/null 2>&1 &
    done

elif [ "$MODE" == "rolling" ]; then
    # Rolling: start each NF with delay between each
    for nf in $NFS; do
        docker exec $nf supervisorctl start $nf >/dev/null 2>&1 &
        sleep $DELAY
    done
    
else
    # Concurrent: all start simultaneously
    for nf in $NFS; do
        docker exec $nf supervisorctl start $nf >/dev/null 2>&1 &
    done
fi

wait