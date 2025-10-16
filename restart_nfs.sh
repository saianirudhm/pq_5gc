#!/bin/bash
set -euo pipefail

NFS="nrf ausf udr udm smf amf pcf bsf nssf"

for nf in $NFS; do
    docker exec $nf supervisorctl restart $nf &
done

wait