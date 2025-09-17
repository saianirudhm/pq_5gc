#!/bin/bash
set -e

echo "Stopping NR + UE stack..."
docker compose -f nr-ue.yaml down

echo "Stopping NR + gNB stack..."
docker compose -f nr-gnb.yaml down

echo "Stopping main Docker Compose stack..."
docker compose down

echo "All stacks are down!"

