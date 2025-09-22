#!/bin/bash
set -euo pipefail

ITERATIONS=10
LOG_DIR="ue_logs"
LOG_FILE="$LOG_DIR/ue_times.log"

# Make sure log directory exists
mkdir -p "$LOG_DIR"

# Start with a fresh log file
> "$LOG_FILE"

for i in $(seq 1 $ITERATIONS); do
    echo "[*] Iteration $i: Bringing the system down"
    ./down.sh

    echo "[*] Iteration $i: Bringing the system up"
    ./up.sh

    sleep 1

    echo "[*] Iteration $i: Copying UE log"
    # Copy the UE log from container
    docker cp ue:/tmp/ue_times.log "$LOG_DIR/ue_times_temp.log"

    # Append the single value to the master log file
    tail -n 1 "$LOG_DIR/ue_times_temp.log" >> "$LOG_FILE"

    echo "[+] Iteration $i complete"
    echo "-----------------------------"
done
