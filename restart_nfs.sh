#!/bin/bash
set -euo pipefail

# NFS="nrf scp ausf udr udm smf amf pcf bsf"
NFS="nrf scp ausf udr udm smf amf pcf bsf"
MODE=${1:-concurrent}  # Default to concurrent, pass "sequential" or "staggered" as arg

ROLLING_DELAY=2.0
STAGGERED_DELAY=1.0

if [ "$MODE" == "sequential" ]; then
    # Fully sequential: stop all, then start all one-by-one
    for nf in $NFS; do
        docker exec $nf supervisorctl stop $nf >/dev/null 2>&1 &
    done
    
    wait
    
    for nf in $NFS; do
        docker exec $nf supervisorctl start $nf >/dev/null 2>&1
    done
    
elif [ "$MODE" == "staggered" ]; then
    # Staggered: NRF, SCP get head start, then rest in parallel
    # Stop all first
    for nf in $NFS; do
        docker exec $nf supervisorctl stop $nf >/dev/null 2>&1 &
    done
    
    wait
    
    # Start critical services first with delays
    docker exec nrf supervisorctl start nrf >/dev/null 2>&1 &
    sleep $STAGGERED_DELAY
    
docker exec scp supervisorctl start scp >/dev/null 2>&1 &
sleep $STAGGERED_DELAY

    # Start all remaining NFs in parallel
    for nf in ausf udr udm smf amf pcf bsf; do
        docker exec $nf supervisorctl start $nf >/dev/null 2>&1 &
    done

elif [ "$MODE" == "rolling" ]; then
    # Rolling: Start each NF with small delay between each
    # Stop all first
    for nf in $NFS; do
        docker exec $nf supervisorctl stop $nf >/dev/null 2>&1 &
    done
    
    wait
    
    # Start NFs one by one with 0.1s delay
    for nf in $NFS; do
        docker exec $nf supervisorctl start $nf >/dev/null 2>&1 &
        sleep $ROLLING_DELAY
    done
    
else
    # Concurrent: all restart simultaneously
    for nf in $NFS; do
        docker exec $nf supervisorctl restart $nf >/dev/null 2>&1 &
    done
fi

wait