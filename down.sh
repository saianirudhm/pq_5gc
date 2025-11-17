#!/bin/bash
set -e

echo "Stopping NR + UE stack..."
docker compose -f nr-ue.yaml down -t 2

echo "Stopping NR + gNB stack..."
docker compose -f nr-gnb.yaml down -t 2

echo "Stopping main Docker Compose stack..."
docker compose down -t 2

echo "All stacks are down!"

