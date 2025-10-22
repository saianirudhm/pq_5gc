#!/bin/bash
set -e

NFS="nrf scp ausf udr udm smf amf pcf bsf"

for nf in $NFS; do
    ./gen-nf.sh $nf
done
